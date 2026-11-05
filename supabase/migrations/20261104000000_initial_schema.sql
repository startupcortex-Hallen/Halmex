-- BriquePRO white-label — initial schema
-- Safe to run on a fresh project; uses IF NOT EXISTS where possible.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- Core tenancy
-- ---------------------------------------------------------------------------

create table if not exists public.profiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  name text not null default '',
  email text,
  phone text,
  avatar_url text,
  role text not null default 'owner',
  is_platform_admin boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.stores (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  slug text not null unique,
  owner_name text not null default '',
  logo_url text,
  cover_url text,
  description text not null default '',
  whatsapp text,
  phone text,
  city text,
  state text,
  is_public boolean not null default false,
  primary_color text not null default '#2bcc7c',
  bank_name text,
  pix_key_type text not null default 'CPF',
  pix_key text,
  pix_receiver_name text,
  pix_receiver_city text,
  document_emitter_name text,
  document_emitter_document text,
  plan_slug text not null default 'trial',
  plan_name text not null default 'Trial',
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.store_members (
  store_id uuid not null references public.stores(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'owner',
  created_at timestamptz not null default now(),
  primary key (store_id, user_id)
);

create table if not exists public.plans (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,
  price_cents integer not null default 0,
  cycle_months integer not null default 1,
  limits jsonb not null default '{}'::jsonb,
  description text not null default '',
  checkout_url text,
  popular boolean not null default false,
  active boolean not null default true,
  sort_order integer not null default 0,
  kiwify_offer_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  plan_id uuid references public.plans(id),
  status text not null default 'trialing',
  started_at timestamptz not null default now(),
  current_period_end timestamptz not null default now() + interval '3 days',
  trial_ends_at timestamptz,
  canceled_at timestamptz,
  provider text not null default 'kiwify',
  provider_subscription_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  store_id uuid references public.stores(id) on delete set null,
  subscription_id uuid references public.subscriptions(id) on delete set null,
  provider text not null default 'kiwify',
  provider_order_id text not null unique,
  status text not null,
  amount_cents integer not null default 0,
  paid_at timestamptz,
  raw_payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.webhook_events (
  id uuid primary key default gen_random_uuid(),
  provider text not null,
  event_id text not null,
  event_type text,
  payload jsonb not null default '{}'::jsonb,
  processed_at timestamptz,
  error text,
  created_at timestamptz not null default now(),
  unique (provider, event_id)
);

create table if not exists public.usage_counters (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  feature text not null,
  period_start date not null,
  used integer not null default 0,
  limit_value integer not null default 0,
  updated_at timestamptz not null default now(),
  unique (store_id, feature, period_start)
);

create table if not exists public.usage_events (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  feature text not null,
  amount integer not null default 1,
  reference_id text,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Catalog and inventory
-- ---------------------------------------------------------------------------

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  name text not null,
  description text not null default '',
  category text,
  image_url text,
  sku text,
  condition text not null default 'Usado',
  cost_cents integer not null default 0 check (cost_cents >= 0),
  price_cents integer not null default 0 check (price_cents >= 0),
  stock_quantity integer not null default 1 check (stock_quantity >= 0),
  min_stock integer not null default 0 check (min_stock >= 0),
  status text not null default 'AVAILABLE',
  imei text,
  serial_number text,
  brand text,
  model text,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.inventory_movements (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  type text not null,
  quantity integer not null default 0,
  unit_cost_cents integer not null default 0,
  reason text,
  reference_type text,
  reference_id text,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Commercial
-- ---------------------------------------------------------------------------

create table if not exists public.customers (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  name text not null,
  phone text,
  email text,
  document text,
  address text,
  notes text,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.sales (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  customer_id uuid references public.customers(id) on delete set null,
  customer_name text not null default 'Cliente avulso',
  customer_phone text,
  payment_type text not null default 'CASH',
  status text not null default 'COMPLETED',
  total_cents integer not null default 0,
  cost_cents integer not null default 0,
  sold_at timestamptz not null default now(),
  delivery_type text not null default 'pickup',
  warranty_days integer not null default 0,
  notes text not null default '',
  due_date timestamptz,
  installments integer not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.sale_items (
  id uuid primary key default gen_random_uuid(),
  sale_id uuid not null references public.sales(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  product_name text not null,
  quantity integer not null default 1 check (quantity > 0),
  unit_price_cents integer not null default 0,
  unit_cost_cents integer not null default 0,
  image_url text
);

create table if not exists public.fiados (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  customer_id uuid references public.customers(id) on delete set null,
  customer_name text not null,
  customer_phone text,
  total_cents integer not null default 0,
  paid_cents integer not null default 0,
  status text not null default 'OPEN',
  description text not null default '',
  sale_id uuid references public.sales(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.fiado_installments (
  id uuid primary key default gen_random_uuid(),
  fiado_id uuid not null references public.fiados(id) on delete cascade,
  number integer not null default 1,
  due_date date not null,
  amount_cents integer not null default 0,
  paid_cents integer not null default 0,
  paid_at timestamptz
);

create table if not exists public.financial_transactions (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  type text not null,
  category text not null default 'sale',
  amount_cents integer not null default 0,
  description text not null default '',
  reference_type text,
  reference_id text,
  occurred_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Service, warranties, documents
-- ---------------------------------------------------------------------------

create table if not exists public.service_orders (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  customer_name text not null,
  customer_phone text,
  customer_document text,
  device text not null,
  imei text,
  service_description text not null,
  entry_condition text,
  status text not null default 'OPEN',
  opened_at timestamptz not null default now(),
  estimated_delivery timestamptz,
  service_value_cents integer not null default 0,
  parts_cost_cents integer not null default 0,
  notes text not null default '',
  delivered_at timestamptz,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.warranties (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  customer_name text not null,
  customer_phone text,
  product_name text not null,
  starts_at timestamptz not null default now(),
  ends_at timestamptz not null,
  sale_id uuid references public.sales(id) on delete set null,
  service_order_id uuid references public.service_orders(id) on delete set null,
  terms text not null default '',
  status text not null default 'ACTIVE',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.documents (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  type text not null,
  reference_type text,
  reference_id text,
  storage_path text,
  number text,
  issued_at timestamptz not null default now(),
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Radar / marketplace
-- ---------------------------------------------------------------------------

create table if not exists public.radar_searches (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  name text not null,
  description text not null default '',
  term text not null,
  source text not null default 'OLX',
  min_price_cents integer not null default 0,
  max_price_cents integer not null default 0,
  state text not null default '',
  city text not null default '',
  frequency_minutes integer not null default 60,
  active boolean not null default true,
  mode text not null default 'AUTOMATIC',
  last_run_at timestamptz,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.search_runs (
  id uuid primary key default gen_random_uuid(),
  search_id uuid not null references public.radar_searches(id) on delete cascade,
  store_id uuid not null references public.stores(id) on delete cascade,
  status text not null default 'RUNNING',
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  items_found integer not null default 0,
  error text,
  created_at timestamptz not null default now()
);

create table if not exists public.opportunities (
  id uuid primary key default gen_random_uuid(),
  search_id uuid references public.radar_searches(id) on delete cascade,
  store_id uuid not null references public.stores(id) on delete cascade,
  source text not null,
  external_id text not null,
  title text not null,
  description text not null default '',
  price_cents integer not null default 0,
  average_price_cents integer not null default 0,
  location text not null default '',
  url text not null default '',
  image_url text,
  found_at timestamptz not null default now(),
  status text not null default 'NEW',
  created_at timestamptz not null default now(),
  unique (store_id, source, external_id)
);

create table if not exists public.marketplace_listings (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  source text not null default 'BRIQUEPRO',
  external_id text,
  title text not null,
  description text not null default '',
  price_cents integer not null default 0,
  status text not null default 'DRAFT',
  url text,
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- AI / IMEI / notifications / growth / audit
-- ---------------------------------------------------------------------------

create table if not exists public.ai_generations (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  product text not null default '',
  platform text not null default '',
  content text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.ai_messages (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,
  role text not null default 'user',
  content text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.ai_usage (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  feature text not null,
  model text not null default 'gemini-2.0-flash',
  input_tokens integer not null default 0,
  output_tokens integer not null default 0,
  cost_cents integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.imei_queries (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,
  imei text not null,
  result text not null default '',
  regular boolean,
  provider text not null default 'local',
  cost_cents integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,
  kind text not null default 'SYSTEM',
  title text not null,
  body text not null default '',
  action_url text,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.notification_preferences (
  user_id uuid primary key references auth.users(id) on delete cascade,
  store_id uuid references public.stores(id) on delete cascade,
  telegram_chat_id text,
  push_token text,
  email text,
  whatsapp text,
  updated_at timestamptz not null default now()
);

create table if not exists public.referrals (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  code text not null unique,
  referred_store_id uuid references public.stores(id) on delete set null,
  status text not null default 'PENDING',
  reward_cents integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  store_id uuid references public.stores(id) on delete set null,
  user_id uuid references auth.users(id) on delete set null,
  action text not null,
  entity text not null,
  entity_id text,
  before jsonb,
  after jsonb,
  ip text,
  user_agent text,
  created_at timestamptz not null default now()
);

create table if not exists public.app_settings (
  key text primary key,
  value jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

create table if not exists public.rate_limits (
  id uuid primary key default gen_random_uuid(),
  key text not null,
  window_start timestamptz not null,
  count integer not null default 0,
  unique (key, window_start)
);

-- ---------------------------------------------------------------------------
-- Indexes
-- ---------------------------------------------------------------------------

create index if not exists idx_store_members_user on public.store_members(user_id);
create index if not exists idx_products_store on public.products(store_id) where deleted_at is null;
create index if not exists idx_sales_store_date on public.sales(store_id, sold_at desc);
create index if not exists idx_sale_items_sale on public.sale_items(sale_id);
create index if not exists idx_fiados_store on public.fiados(store_id, created_at desc);
create index if not exists idx_fiado_installments_fiado on public.fiado_installments(fiado_id);
create index if not exists idx_service_orders_store on public.service_orders(store_id, opened_at desc) where deleted_at is null;
create index if not exists idx_radar_searches_store on public.radar_searches(store_id) where deleted_at is null;
create index if not exists idx_opportunities_store on public.opportunities(store_id, found_at desc);
create index if not exists idx_opportunities_search on public.opportunities(search_id);
create index if not exists idx_notifications_store on public.notifications(store_id, created_at desc);
create index if not exists idx_usage_counters_store on public.usage_counters(store_id, period_start);
create index if not exists idx_audit_logs_store on public.audit_logs(store_id, created_at desc);

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function public.current_store_ids()
returns setof uuid
language sql
stable
security definer
set search_path = public
as $$
  select store_id from public.store_members where user_id = auth.uid();
$$;

create or replace function public.has_store_role(p_store_id uuid, p_roles text[] default null)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.store_members
    where store_id = p_store_id
      and user_id = auth.uid()
      and (p_roles is null or role = any(p_roles))
  );
$$;

create or replace function public.is_platform_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((select is_platform_admin from public.profiles where user_id = auth.uid()), false);
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (user_id, name, email)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'name', split_part(coalesce(new.email, ''), '@', 1)),
    new.email
  )
  on conflict (user_id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.bootstrap_store(p_name text)
returns public.stores
language plpgsql
security definer
set search_path = public
as $$
declare
  v_store public.stores;
  v_slug text;
  v_trial public.plans;
begin
  select * into v_store
  from public.stores
  where owner_id = auth.uid() and deleted_at is null
  order by created_at
  limit 1;

  if found then
    return v_store;
  end if;

  v_slug := lower(regexp_replace(coalesce(nullif(trim(p_name), ''), 'minha-loja'), '[^a-zA-Z0-9]+', '-', 'g'));
  v_slug := trim(both '-' from v_slug);
  if v_slug = '' then v_slug := 'minha-loja'; end if;
  if exists (select 1 from public.stores where slug = v_slug) then
    v_slug := v_slug || '-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 6);
  end if;

  insert into public.stores (owner_id, name, slug, owner_name, plan_slug, plan_name)
  values (
    auth.uid(),
    coalesce(nullif(trim(p_name), ''), 'Minha loja'),
    v_slug,
    coalesce(nullif(trim(p_name), ''), 'Minha loja'),
    'trial',
    'Trial'
  )
  returning * into v_store;

  insert into public.store_members (store_id, user_id, role)
  values (v_store.id, auth.uid(), 'owner')
  on conflict do nothing;

  select * into v_trial from public.plans where slug = 'trial' limit 1;
  insert into public.subscriptions (store_id, plan_id, status, current_period_end, trial_ends_at)
  values (v_store.id, v_trial.id, 'trialing', now() + interval '3 days', now() + interval '3 days');

  return v_store;
end;
$$;

-- ---------------------------------------------------------------------------
-- Dashboard
-- ---------------------------------------------------------------------------

create or replace function public.dashboard_stats(
  p_store_id uuid,
  p_from timestamptz,
  p_to timestamptz
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_revenue integer;
  v_investment integer;
  v_stock integer;
  v_sold integer;
  v_sales integer;
  v_products integer;
  v_fiado integer;
  v_os integer;
  v_warranties integer;
  v_opportunities integer;
  v_goal integer;
begin
  if not public.has_store_role(p_store_id) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;

  select coalesce(sum(total_cents), 0), coalesce(sum(cost_cents), 0), count(*)
    into v_revenue, v_investment, v_sales
  from public.sales
  where store_id = p_store_id and sold_at between p_from and p_to and status <> 'CANCELED';

  select coalesce(sum(cost_cents * stock_quantity), 0), count(*)
    into v_stock, v_products
  from public.products
  where store_id = p_store_id and deleted_at is null;

  select coalesce(sum(quantity), 0)
    into v_sold
  from public.sale_items si
  join public.sales s on s.id = si.sale_id
  where s.store_id = p_store_id and s.sold_at between p_from and p_to and s.status <> 'CANCELED';

  select coalesce(sum(greatest(total_cents - paid_cents, 0)), 0)
    into v_fiado
  from public.fiados
  where store_id = p_store_id and status not in ('PAID', 'CANCELED');

  select count(*) into v_os
  from public.service_orders
  where store_id = p_store_id and status = 'OPEN' and deleted_at is null;

  select count(*) into v_warranties
  from public.warranties
  where store_id = p_store_id and ends_at >= now() and status <> 'CANCELED';

  select count(*) into v_opportunities
  from public.opportunities
  where store_id = p_store_id;

  select coalesce((value->>'goal_cents')::integer, 500000) into v_goal
  from public.app_settings where key = 'dashboard_goal_' || p_store_id::text limit 1;

  return jsonb_build_object(
    'revenue_cents', v_revenue,
    'investment_cents', v_investment,
    'stock_value_cents', v_stock,
    'sold_count', v_sold,
    'profit_cents', v_revenue - v_investment,
    'goal_cents', coalesce(v_goal, 500000),
    'sales_count', v_sales,
    'products_count', v_products,
    'open_fiado_cents', v_fiado,
    'open_service_orders', v_os,
    'active_warranties', v_warranties,
    'opportunities_count', v_opportunities
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Atomic sale creation
-- ---------------------------------------------------------------------------

create or replace function public.create_sale(
  p_store_id uuid,
  p_customer_id uuid,
  p_customer_name text,
  p_customer_phone text,
  p_payment_type text,
  p_delivery_type text,
  p_warranty_days integer,
  p_notes text,
  p_due_date timestamptz,
  p_installments integer,
  p_items jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_sale public.sales;
  v_item jsonb;
  v_total integer := 0;
  v_cost integer := 0;
  v_fiado_id uuid;
  v_count integer := greatest(coalesce(p_installments, 1), 1);
  v_base integer;
  v_due date;
begin
  if not public.has_store_role(p_store_id) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;

  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'sale requires at least one item';
  end if;

  for v_item in select * from jsonb_array_elements(p_items)
  loop
    v_total := v_total + ((v_item->>'unit_price_cents')::integer * (v_item->>'quantity')::integer);
    v_cost := v_cost + ((v_item->>'unit_cost_cents')::integer * (v_item->>'quantity')::integer);
  end loop;

  insert into public.sales (
    store_id, customer_id, customer_name, customer_phone, payment_type, status,
    total_cents, cost_cents, sold_at, delivery_type, warranty_days, notes, due_date, installments
  ) values (
    p_store_id, p_customer_id, coalesce(nullif(p_customer_name, ''), 'Cliente avulso'),
    p_customer_phone, p_payment_type,
    case when p_payment_type = 'FIADO' then 'PENDING' else 'COMPLETED' end,
    v_total, v_cost, now(), coalesce(p_delivery_type, 'pickup'),
    coalesce(p_warranty_days, 0), coalesce(p_notes, ''), p_due_date, v_count
  ) returning * into v_sale;

  for v_item in select * from jsonb_array_elements(p_items)
  loop
    insert into public.sale_items (
      sale_id, product_id, product_name, quantity, unit_price_cents, unit_cost_cents, image_url
    ) values (
      v_sale.id,
      nullif(v_item->>'product_id', '')::uuid,
      coalesce(v_item->>'product_name', 'Produto'),
      (v_item->>'quantity')::integer,
      (v_item->>'unit_price_cents')::integer,
      (v_item->>'unit_cost_cents')::integer,
      v_item->>'image_url'
    );

    if nullif(v_item->>'product_id', '') is not null then
      perform 1
      from public.products
      where id = (v_item->>'product_id')::uuid and store_id = p_store_id
      for update;

      if not found then
        raise exception 'product not found: %', v_item->>'product_id';
      end if;

      if (select stock_quantity from public.products where id = (v_item->>'product_id')::uuid and store_id = p_store_id)
         < (v_item->>'quantity')::integer then
        raise exception 'insufficient stock for product %', v_item->>'product_name';
      end if;

      update public.products
      set stock_quantity = stock_quantity - (v_item->>'quantity')::integer,
          status = case when stock_quantity - (v_item->>'quantity')::integer <= 0 then 'SOLD' else status end,
          updated_at = now()
      where id = (v_item->>'product_id')::uuid and store_id = p_store_id;

      insert into public.inventory_movements (
        store_id, product_id, type, quantity, unit_cost_cents, reason, reference_type, reference_id
      ) values (
        p_store_id, (v_item->>'product_id')::uuid, 'SALE', -((v_item->>'quantity')::integer),
        (v_item->>'unit_cost_cents')::integer, 'Venda', 'sale', v_sale.id::text
      );
    end if;
  end loop;

  insert into public.financial_transactions (
    store_id, type, category, amount_cents, description, reference_type, reference_id, occurred_at
  ) values (
    p_store_id, 'INCOME', 'sale', v_total, 'Venda', 'sale', v_sale.id::text, now()
  );

  if p_payment_type = 'FIADO' then
    insert into public.fiados (
      store_id, customer_id, customer_name, customer_phone, total_cents, paid_cents,
      status, description, sale_id
    ) values (
      p_store_id, p_customer_id, v_sale.customer_name, p_customer_phone, v_total, 0,
      'OPEN', (select string_agg(product_name, ', ') from public.sale_items where sale_id = v_sale.id),
      v_sale.id
    ) returning id into v_fiado_id;

    v_base := v_total / v_count;
    for i in 1..v_count loop
      v_due := (coalesce(p_due_date, now())::date + ((i - 1) * interval '1 month'))::date;
      insert into public.fiado_installments (fiado_id, number, due_date, amount_cents)
      values (v_fiado_id, i, v_due, case when i = v_count then v_total - v_base * (v_count - 1) else v_base end);
    end loop;
  end if;

  if coalesce(p_warranty_days, 0) > 0 then
    insert into public.warranties (
      store_id, customer_name, customer_phone, product_name, starts_at, ends_at, sale_id, terms
    ) values (
      p_store_id, v_sale.customer_name, p_customer_phone,
      (select string_agg(product_name, ', ') from public.sale_items where sale_id = v_sale.id),
      now(), now() + make_interval(days => p_warranty_days), v_sale.id,
      'Garantia de ' || p_warranty_days || ' dias.'
    );
  end if;

  insert into public.notifications (store_id, kind, title, body, action_url)
  values (p_store_id, 'SALE', 'Nova venda registrada',
          'Venda de ' || (v_total / 100.0)::text || ' para ' || v_sale.customer_name, '/vendas');

  return jsonb_build_object(
    'id', v_sale.id,
    'store_id', v_sale.store_id,
    'customer_name', v_sale.customer_name,
    'customer_phone', v_sale.customer_phone,
    'payment_type', v_sale.payment_type,
    'status', v_sale.status,
    'total_cents', v_sale.total_cents,
    'cost_cents', v_sale.cost_cents,
    'sold_at', v_sale.sold_at,
    'delivery_type', v_sale.delivery_type,
    'warranty_days', v_sale.warranty_days,
    'notes', v_sale.notes,
    'due_date', v_sale.due_date,
    'installments', v_sale.installments
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Fiado payment
-- ---------------------------------------------------------------------------

create or replace function public.register_fiado_payment(
  p_store_id uuid,
  p_fiado_id uuid,
  p_amount_cents integer,
  p_paid_at timestamptz
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_fiado public.fiados;
  v_remaining integer;
  v_installment public.fiado_installments;
begin
  if not public.has_store_role(p_store_id) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;
  if p_amount_cents <= 0 then
    raise exception 'amount must be positive';
  end if;

  select * into v_fiado from public.fiados
  where id = p_fiado_id and store_id = p_store_id
  for update;

  if not found then raise exception 'fiado not found'; end if;

  v_remaining := p_amount_cents;

  for v_installment in
    select * from public.fiado_installments
    where fiado_id = p_fiado_id and paid_cents < amount_cents
    order by number
  loop
    exit when v_remaining <= 0;
    declare
      v_pay integer := least(v_remaining, v_installment.amount_cents - v_installment.paid_cents);
    begin
      update public.fiado_installments
      set paid_cents = paid_cents + v_pay,
          paid_at = case when paid_cents + v_pay >= amount_cents then coalesce(p_paid_at, now()) else paid_at end
      where id = v_installment.id;
      v_remaining := v_remaining - v_pay;
    end;
  end loop;

  update public.fiados
  set paid_cents = least(paid_cents + p_amount_cents, total_cents),
      status = case when paid_cents + p_amount_cents >= total_cents then 'PAID' else 'PARTIAL' end,
      updated_at = now()
  where id = p_fiado_id;

  insert into public.financial_transactions (
    store_id, type, category, amount_cents, description, reference_type, reference_id, occurred_at
  ) values (
    p_store_id, 'INCOME', 'fiado_payment', p_amount_cents, 'Recebimento de fiado',
    'fiado', p_fiado_id::text, coalesce(p_paid_at, now())
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Usage / quotas
-- ---------------------------------------------------------------------------

create or replace function public.my_usage(p_store_id uuid)
returns table(feature text, used integer, limit_value integer, period_start date)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_limits jsonb;
  v_period date := date_trunc('month', now())::date;
begin
  if not public.has_store_role(p_store_id) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;

  select p.limits into v_limits
  from public.subscriptions s
  join public.plans p on p.id = s.plan_id
  where s.store_id = p_store_id and s.status in ('active', 'trialing', 'past_due')
  order by s.created_at desc
  limit 1;

  v_limits := coalesce(v_limits, '{"searches":1,"frequency_minutes":60,"imei_per_month":0,"ai_per_month":0,"listings":0}'::jsonb);

  return query
  select 'Busca automática'::text, coalesce(uc.used, 0), coalesce((v_limits->>'searches')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'searches' and uc.period_start = v_period
  union all
  select 'Validador de IMEI', coalesce(uc.used, 0), coalesce((v_limits->>'imei_per_month')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'imei' and uc.period_start = v_period
  union all
  select 'IA de negociação', coalesce(uc.used, 0), coalesce((v_limits->>'ai_per_month')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'ai' and uc.period_start = v_period
  union all
  select 'Anúncios', coalesce(uc.used, 0), coalesce((v_limits->>'listings')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'listings' and uc.period_start = v_period;
end;
$$;

create or replace function public.consume_quota(
  p_store_id uuid,
  p_feature text,
  p_amount integer default 1
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_period date := date_trunc('month', now())::date;
  v_limit integer;
  v_used integer;
  v_limits jsonb;
begin
  if not public.has_store_role(p_store_id) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;
  if p_amount <= 0 then raise exception 'amount must be positive'; end if;

  select p.limits into v_limits
  from public.subscriptions s
  join public.plans p on p.id = s.plan_id
  where s.store_id = p_store_id and s.status in ('active', 'trialing', 'past_due')
  order by s.created_at desc
  limit 1;

  v_limit := case p_feature
    when 'searches' then coalesce((v_limits->>'searches')::integer, 1)
    when 'imei' then coalesce((v_limits->>'imei_per_month')::integer, 0)
    when 'ai' then coalesce((v_limits->>'ai_per_month')::integer, 0)
    when 'listings' then coalesce((v_limits->>'listings')::integer, 0)
    else 0
  end;

  if v_limit <= 0 then
    raise exception 'feature not available on current plan';
  end if;

  insert into public.usage_counters (store_id, feature, period_start, used, limit_value)
  values (p_store_id, p_feature, v_period, p_amount, v_limit)
  on conflict (store_id, feature, period_start) do update
    set used = public.usage_counters.used + p_amount,
        limit_value = excluded.limit_value,
        updated_at = now()
    where public.usage_counters.used + p_amount <= excluded.limit_value
  returning used into v_used;

  if v_used is null then
    raise exception 'quota exceeded for %', p_feature;
  end if;

  insert into public.usage_events (store_id, feature, amount)
  values (p_store_id, p_feature, p_amount);

  return jsonb_build_object('feature', p_feature, 'used', v_used, 'limit', v_limit);
end;
$$;

-- ---------------------------------------------------------------------------
-- Subscription activation (webhook)
-- ---------------------------------------------------------------------------

create or replace function public.activate_subscription(
  p_store_id uuid,
  p_plan_slug text,
  p_provider text,
  p_provider_subscription_id text,
  p_period_end timestamptz,
  p_status text default 'active'
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_plan public.plans;
begin
  select * into v_plan from public.plans where slug = p_plan_slug limit 1;
  if not found then raise exception 'plan not found: %', p_plan_slug; end if;

  update public.subscriptions
  set status = 'canceled', canceled_at = now(), updated_at = now()
  where store_id = p_store_id and status in ('active', 'trialing', 'past_due');

  insert into public.subscriptions (
    store_id, plan_id, status, started_at, current_period_end,
    provider, provider_subscription_id
  ) values (
    p_store_id, v_plan.id, p_status, now(), p_period_end,
    p_provider, p_provider_subscription_id
  );

  update public.stores
  set plan_slug = v_plan.slug, plan_name = v_plan.name, updated_at = now()
  where id = p_store_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- Triggers
-- ---------------------------------------------------------------------------

do $$
declare
  t text;
begin
  foreach t in array array[
    'profiles','stores','plans','subscriptions','products','customers','sales',
    'fiados','service_orders','warranties','radar_searches','marketplace_listings'
  ]
  loop
    execute format('drop trigger if exists set_updated_at on public.%I', t);
    execute format('create trigger set_updated_at before update on public.%I for each row execute function public.set_updated_at()', t);
  end loop;
end $$;

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.stores enable row level security;
alter table public.store_members enable row level security;
alter table public.plans enable row level security;
alter table public.subscriptions enable row level security;
alter table public.payments enable row level security;
alter table public.webhook_events enable row level security;
alter table public.usage_counters enable row level security;
alter table public.usage_events enable row level security;
alter table public.products enable row level security;
alter table public.inventory_movements enable row level security;
alter table public.customers enable row level security;
alter table public.sales enable row level security;
alter table public.sale_items enable row level security;
alter table public.fiados enable row level security;
alter table public.fiado_installments enable row level security;
alter table public.financial_transactions enable row level security;
alter table public.service_orders enable row level security;
alter table public.warranties enable row level security;
alter table public.documents enable row level security;
alter table public.radar_searches enable row level security;
alter table public.search_runs enable row level security;
alter table public.opportunities enable row level security;
alter table public.marketplace_listings enable row level security;
alter table public.ai_generations enable row level security;
alter table public.ai_messages enable row level security;
alter table public.ai_usage enable row level security;
alter table public.imei_queries enable row level security;
alter table public.notifications enable row level security;
alter table public.notification_preferences enable row level security;
alter table public.referrals enable row level security;
alter table public.audit_logs enable row level security;
alter table public.app_settings enable row level security;
alter table public.rate_limits enable row level security;

-- profiles
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles for select using (user_id = auth.uid() or public.is_platform_admin());
drop policy if exists profiles_update on public.profiles;
create policy profiles_update on public.profiles for update using (user_id = auth.uid() or public.is_platform_admin()) with check (user_id = auth.uid() or public.is_platform_admin());
drop policy if exists profiles_insert on public.profiles;
create policy profiles_insert on public.profiles for insert with check (user_id = auth.uid());

-- stores
drop policy if exists stores_select on public.stores;
create policy stores_select on public.stores for select using (
  owner_id = auth.uid()
  or exists (select 1 from public.store_members m where m.store_id = stores.id and m.user_id = auth.uid())
  or (is_public and deleted_at is null)
  or public.is_platform_admin()
);
drop policy if exists stores_insert on public.stores;
create policy stores_insert on public.stores for insert with check (owner_id = auth.uid() or public.is_platform_admin());
drop policy if exists stores_update on public.stores;
create policy stores_update on public.stores for update using (owner_id = auth.uid() or public.is_platform_admin()) with check (owner_id = auth.uid() or public.is_platform_admin());

-- store_members
drop policy if exists store_members_select on public.store_members;
create policy store_members_select on public.store_members for select using (user_id = auth.uid() or public.has_store_role(store_id) or public.is_platform_admin());
drop policy if exists store_members_write on public.store_members;
create policy store_members_write on public.store_members for all using (public.has_store_role(store_id, array['owner']) or public.is_platform_admin()) with check (public.has_store_role(store_id, array['owner']) or public.is_platform_admin());

-- plans (public read)
drop policy if exists plans_select on public.plans;
create policy plans_select on public.plans for select using (true);
drop policy if exists plans_write on public.plans;
create policy plans_write on public.plans for all using (public.is_platform_admin()) with check (public.is_platform_admin());

-- subscriptions/payments (member read; service role writes)
drop policy if exists subscriptions_select on public.subscriptions;
create policy subscriptions_select on public.subscriptions for select using (public.has_store_role(store_id) or public.is_platform_admin());
drop policy if exists payments_select on public.payments;
create policy payments_select on public.payments for select using (public.has_store_role(store_id) or public.is_platform_admin());
drop policy if exists webhook_events_select on public.webhook_events;
create policy webhook_events_select on public.webhook_events for select using (public.is_platform_admin());

-- usage
drop policy if exists usage_counters_select on public.usage_counters;
create policy usage_counters_select on public.usage_counters for select using (public.has_store_role(store_id) or public.is_platform_admin());
drop policy if exists usage_events_select on public.usage_events;
create policy usage_events_select on public.usage_events for select using (public.has_store_role(store_id) or public.is_platform_admin());

-- tenant tables: generic member policies
do $$
declare
  t text;
begin
  foreach t in array array[
    'products','inventory_movements','customers','sales','fiados','financial_transactions',
    'service_orders','warranties','documents','radar_searches','search_runs','opportunities',
    'ai_generations','ai_messages','ai_usage','imei_queries','notifications','referrals'
  ]
  loop
    execute format('drop policy if exists %I_select on public.%I', t, t);
    execute format('create policy %I_select on public.%I for select using (public.has_store_role(store_id) or public.is_platform_admin())', t, t);
    execute format('drop policy if exists %I_write on public.%I', t, t);
    execute format('create policy %I_write on public.%I for all using (public.has_store_role(store_id, array[''owner'',''manager'',''seller'',''finance'']) or public.is_platform_admin()) with check (public.has_store_role(store_id, array[''owner'',''manager'',''seller'',''finance'']) or public.is_platform_admin())', t, t);
  end loop;
end $$;

-- public product read for storefront
drop policy if exists products_public_read on public.products;
create policy products_public_read on public.products for select using (
  deleted_at is null and status = 'AVAILABLE'
  and exists (select 1 from public.stores s where s.id = products.store_id and s.is_public and s.deleted_at is null)
);

-- sale items join policy
drop policy if exists sale_items_select on public.sale_items;
create policy sale_items_select on public.sale_items for select using (
  exists (select 1 from public.sales s where s.id = sale_items.sale_id and (public.has_store_role(s.store_id) or public.is_platform_admin()))
);
drop policy if exists sale_items_write on public.sale_items;
create policy sale_items_write on public.sale_items for all using (
  exists (select 1 from public.sales s where s.id = sale_items.sale_id and public.has_store_role(s.store_id))
) with check (
  exists (select 1 from public.sales s where s.id = sale_items.sale_id and public.has_store_role(s.store_id))
);

-- fiado installments
drop policy if exists fiado_installments_select on public.fiado_installments;
create policy fiado_installments_select on public.fiado_installments for select using (
  exists (select 1 from public.fiados f where f.id = fiado_installments.fiado_id and (public.has_store_role(f.store_id) or public.is_platform_admin()))
);
drop policy if exists fiado_installments_write on public.fiado_installments;
create policy fiado_installments_write on public.fiado_installments for all using (
  exists (select 1 from public.fiados f where f.id = fiado_installments.fiado_id and public.has_store_role(f.store_id))
) with check (
  exists (select 1 from public.fiados f where f.id = fiado_installments.fiado_id and public.has_store_role(f.store_id))
);

-- marketplace listings public read
drop policy if exists marketplace_public_read on public.marketplace_listings;
create policy marketplace_public_read on public.marketplace_listings for select using (status = 'PUBLISHED');

-- notification preferences
drop policy if exists notification_preferences_own on public.notification_preferences;
create policy notification_preferences_own on public.notification_preferences for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- audit/admin
drop policy if exists audit_logs_admin on public.audit_logs;
create policy audit_logs_admin on public.audit_logs for select using (public.is_platform_admin());
drop policy if exists app_settings_read on public.app_settings;
create policy app_settings_read on public.app_settings for select using (true);
drop policy if exists app_settings_write on public.app_settings;
create policy app_settings_write on public.app_settings for all using (public.is_platform_admin()) with check (public.is_platform_admin());

-- ---------------------------------------------------------------------------
-- Storage buckets
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public)
values
  ('product-images', 'product-images', true),
  ('store-assets', 'store-assets', true),
  ('documents', 'documents', false)
on conflict (id) do nothing;

drop policy if exists product_images_public_read on storage.objects;
create policy product_images_public_read on storage.objects for select using (bucket_id = 'product-images');
drop policy if exists product_images_write on storage.objects;
create policy product_images_write on storage.objects for insert with check (
  bucket_id = 'product-images' and auth.role() = 'authenticated'
);
drop policy if exists product_images_update on storage.objects;
create policy product_images_update on storage.objects for update using (
  bucket_id = 'product-images' and auth.role() = 'authenticated'
);
drop policy if exists product_images_delete on storage.objects;
create policy product_images_delete on storage.objects for delete using (
  bucket_id = 'product-images' and auth.role() = 'authenticated'
);

drop policy if exists store_assets_public_read on storage.objects;
create policy store_assets_public_read on storage.objects for select using (bucket_id = 'store-assets');
drop policy if exists store_assets_write on storage.objects;
create policy store_assets_write on storage.objects for insert with check (
  bucket_id = 'store-assets' and auth.role() = 'authenticated'
);
drop policy if exists store_assets_update on storage.objects;
create policy store_assets_update on storage.objects for update using (
  bucket_id = 'store-assets' and auth.role() = 'authenticated'
);
drop policy if exists store_assets_delete on storage.objects;
create policy store_assets_delete on storage.objects for delete using (
  bucket_id = 'store-assets' and auth.role() = 'authenticated'
);

drop policy if exists documents_read on storage.objects;
create policy documents_read on storage.objects for select using (
  bucket_id = 'documents' and auth.role() = 'authenticated'
);
drop policy if exists documents_write on storage.objects;
create policy documents_write on storage.objects for insert with check (
  bucket_id = 'documents' and auth.role() = 'authenticated'
);

-- ---------------------------------------------------------------------------
-- Seed plans
-- ---------------------------------------------------------------------------

insert into public.plans (slug, name, price_cents, cycle_months, limits, description, checkout_url, popular, active, sort_order)
values
  ('trial', 'Trial', 0, 0, '{"searches":1,"frequency_minutes":60,"imei_per_month":0,"ai_per_month":0,"listings":0}'::jsonb,
   '3 dias grátis, sem cartão.', null, false, false, 0),
  ('mensal', 'Mensal', 2999, 1, '{"searches":5,"frequency_minutes":60,"imei_per_month":10,"ai_per_month":30,"listings":5}'::jsonb,
   'Flexibilidade total — cancele quando quiser.', null, false, true, 1),
  ('trimestral', 'Trimestral', 7990, 3, '{"searches":10,"frequency_minutes":30,"imei_per_month":30,"ai_per_month":100,"listings":10}'::jsonb,
   'Bom equilíbrio entre preço e prazo.', null, false, true, 2),
  ('anual', 'Anual', 23990, 12, '{"searches":20,"frequency_minutes":15,"imei_per_month":100,"ai_per_month":300,"listings":20}'::jsonb,
   'Maior economia do ano.', null, true, true, 3)
on conflict (slug) do update
set name = excluded.name,
    price_cents = excluded.price_cents,
    cycle_months = excluded.cycle_months,
    limits = excluded.limits,
    description = excluded.description,
    checkout_url = excluded.checkout_url,
    popular = excluded.popular,
    active = excluded.active,
    sort_order = excluded.sort_order;

-- ---------------------------------------------------------------------------
-- Realtime (best-effort; ignore duplicate membership)
-- ---------------------------------------------------------------------------

do $$
declare
  t text;
begin
  foreach t in array array['products','sales','fiados','service_orders','notifications','opportunities']
  loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', t);
    exception when duplicate_object then null;
    end;
  end loop;
end $$;
