-- Cobrança única para liberar a Lista VIP de Fornecedores (R$ 32,00 por padrão).

alter table public.vip_supplier_settings
  add column if not exists price_cents integer not null default 3200;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.vip_supplier_settings'::regclass
      and conname = 'vip_supplier_settings_price_check'
  ) then
    alter table public.vip_supplier_settings
      add constraint vip_supplier_settings_price_check
      check (price_cents >= 0);
  end if;
end $$;

create table if not exists public.vip_supplier_purchases (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  store_id uuid references public.stores(id) on delete set null,
  amount_cents integer not null check (amount_cents >= 0),
  currency text not null default 'BRL',
  status text not null default 'pending',
  provider text not null default 'mercadopago',
  external_reference text not null unique,
  preference_id text,
  payment_id text,
  environment text not null default 'test',
  paid_at timestamptz,
  raw_payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists vip_supplier_purchases_user_idx
  on public.vip_supplier_purchases (user_id, created_at desc);

create index if not exists vip_supplier_purchases_status_idx
  on public.vip_supplier_purchases (status, created_at desc);

create unique index if not exists vip_supplier_purchases_payment_unique
  on public.vip_supplier_purchases (provider, payment_id)
  where payment_id is not null;

drop trigger if exists set_updated_at on public.vip_supplier_purchases;
create trigger set_updated_at
  before update on public.vip_supplier_purchases
  for each row execute function public.set_updated_at();

alter table public.vip_supplier_purchases enable row level security;

drop policy if exists vip_supplier_purchases_select on public.vip_supplier_purchases;
create policy vip_supplier_purchases_select on public.vip_supplier_purchases
  for select using (user_id = auth.uid() or public.is_platform_admin());

create or replace function public.vip_suppliers_has_access()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_platform_admin()
    or coalesce(
      (select price_cents <= 0 from public.vip_supplier_settings limit 1),
      false
    )
    or exists (
      select 1 from public.vip_supplier_purchases
      where user_id = auth.uid() and status = 'approved'
    );
$$;

drop policy if exists vip_suppliers_read on public.vip_suppliers;
create policy vip_suppliers_read on public.vip_suppliers
  for select using (
    public.is_platform_admin()
    or (is_active and public.vip_suppliers_has_access())
  );

drop policy if exists vip_supplier_settings_read on public.vip_supplier_settings;
create policy vip_supplier_settings_read on public.vip_supplier_settings
  for select using (
    public.vip_suppliers_has_access() or public.is_platform_admin()
  );

drop view if exists public.vip_supplier_public_settings;
create view public.vip_supplier_public_settings as
  select
    id,
    title,
    subtitle,
    group_title,
    group_description,
    price_cents,
    disclaimer,
    updated_at
  from public.vip_supplier_settings;

grant select on public.vip_supplier_public_settings to authenticated;
