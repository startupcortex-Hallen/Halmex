-- Mercado Pago checkout support (Checkout Pro), keeping Kiwify as legacy.

alter table public.plans
  add column if not exists checkout_provider text not null default 'kiwify';

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.plans'::regclass
      and conname = 'plans_checkout_provider_check'
  ) then
    alter table public.plans
      add constraint plans_checkout_provider_check
      check (checkout_provider in ('kiwify', 'mercadopago', 'manual'));
  end if;
end $$;

alter table public.payments
  add column if not exists external_reference text,
  add column if not exists preference_id text,
  add column if not exists payment_method text,
  add column if not exists environment text not null default 'production',
  add column if not exists livemode boolean,
  add column if not exists updated_at timestamptz not null default now();

-- The original schema used a global unique constraint on provider_order_id.
-- Mercado Pago and Kiwify IDs must be unique per provider, not globally.
do $$
declare
  constraint_name text;
begin
  for constraint_name in
    select conname
    from pg_constraint
    where conrelid = 'public.payments'::regclass
      and contype = 'u'
      and conkey = array[
        (
          select attnum
          from pg_attribute
          where attrelid = 'public.payments'::regclass
            and attname = 'provider_order_id'
        )
      ]
  loop
    execute format('alter table public.payments drop constraint %I', constraint_name);
  end loop;
end $$;

drop index if exists public.payments_provider_order_id_key;
create unique index if not exists payments_provider_order_unique
  on public.payments (provider, provider_order_id);

create index if not exists payments_external_reference_idx
  on public.payments (external_reference);

create index if not exists payments_environment_idx
  on public.payments (environment, created_at desc);

create table if not exists public.checkout_sessions (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  plan_id uuid not null references public.plans(id) on delete restrict,
  created_by uuid references auth.users(id) on delete set null,
  provider text not null default 'mercadopago',
  provider_preference_id text,
  provider_payment_id text,
  external_reference text not null unique,
  amount_cents integer not null check (amount_cents >= 0),
  currency text not null default 'BRL',
  environment text not null default 'test',
  status text not null default 'created',
  expires_at timestamptz,
  raw_payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists checkout_sessions_store_idx
  on public.checkout_sessions (store_id, created_at desc);

create index if not exists checkout_sessions_preference_idx
  on public.checkout_sessions (provider_preference_id);

create index if not exists checkout_sessions_status_idx
  on public.checkout_sessions (status, created_at desc);

alter table public.checkout_sessions enable row level security;

drop policy if exists checkout_sessions_select on public.checkout_sessions;
create policy checkout_sessions_select on public.checkout_sessions
  for select using (
    public.has_store_role(store_id) or public.is_platform_admin()
  );

drop trigger if exists set_updated_at on public.payments;
create trigger set_updated_at before update on public.payments
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.checkout_sessions;
create trigger set_updated_at before update on public.checkout_sessions
  for each row execute function public.set_updated_at();

-- Existing installations should explicitly choose the provider per plan.
-- New plans created through the admin keep the legacy 'kiwify' default.
update public.plans
set checkout_provider = 'kiwify'
where checkout_provider is null;
