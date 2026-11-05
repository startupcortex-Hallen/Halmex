-- P0: security, storage ownership, sale integrity and business goals
-- Apply after 20261104000000_initial_schema.sql.

-- ---------------------------------------------------------------------------
-- Product cost extras and idempotency columns
-- ---------------------------------------------------------------------------

alter table public.products
  add column if not exists extra_cost_cents integer not null default 0 check (extra_cost_cents >= 0);

alter table public.sales
  add column if not exists client_mutation_id uuid;

alter table public.fiados
  add column if not exists client_mutation_id uuid;

create unique index if not exists ux_sales_store_client_mutation
  on public.sales (store_id, client_mutation_id)
  where client_mutation_id is not null;

create unique index if not exists ux_fiados_store_client_mutation
  on public.fiados (store_id, client_mutation_id)
  where client_mutation_id is not null;

create unique index if not exists ux_fiado_installments_number
  on public.fiado_installments (fiado_id, number);

-- ---------------------------------------------------------------------------
-- Business goals (one goal per store/month, like the original)
-- ---------------------------------------------------------------------------

create table if not exists public.business_goals (
  store_id uuid not null references public.stores(id) on delete cascade,
  year integer not null,
  month integer not null check (month between 1 and 12),
  goal_cents integer not null default 0 check (goal_cents >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (store_id, year, month)
);

alter table public.business_goals enable row level security;

drop policy if exists business_goals_select on public.business_goals;
create policy business_goals_select on public.business_goals
  for select using (public.has_store_role(store_id) or public.is_platform_admin());

drop policy if exists business_goals_write on public.business_goals;
create policy business_goals_write on public.business_goals
  for all using (public.has_store_role(store_id, array['owner','manager','finance']) or public.is_platform_admin())
  with check (public.has_store_role(store_id, array['owner','manager','finance']) or public.is_platform_admin());

drop trigger if exists set_updated_at on public.business_goals;
create trigger set_updated_at before update on public.business_goals
  for each row execute function public.set_updated_at();

create or replace function public.set_business_goal(
  p_store_id uuid,
  p_year integer,
  p_month integer,
  p_goal_cents integer
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.has_store_role(p_store_id, array['owner','manager','finance']) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;
  if p_goal_cents < 0 then raise exception 'goal must be positive'; end if;
  if p_month < 1 or p_month > 12 then raise exception 'invalid month'; end if;

  insert into public.business_goals (store_id, year, month, goal_cents)
  values (p_store_id, p_year, p_month, p_goal_cents)
  on conflict (store_id, year, month) do update
    set goal_cents = excluded.goal_cents,
        updated_at = now();
end;
$$;

create or replace function public.get_business_goal(
  p_store_id uuid,
  p_year integer,
  p_month integer
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_goal integer;
begin
  if not public.has_store_role(p_store_id) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;
  select goal_cents into v_goal
  from public.business_goals
  where store_id = p_store_id and year = p_year and month = p_month;
  return coalesce(v_goal, 0);
end;
$$;

-- ---------------------------------------------------------------------------
-- Dashboard with extra costs and business goal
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

  select coalesce(sum((cost_cents + coalesce(extra_cost_cents, 0)) * stock_quantity), 0), count(*)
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

  select coalesce(goal_cents, 0) into v_goal
  from public.business_goals
  where store_id = p_store_id
    and year = extract(year from p_from)::integer
    and month = extract(month from p_from)::integer;

  return jsonb_build_object(
    'revenue_cents', v_revenue,
    'investment_cents', v_investment,
    'stock_value_cents', v_stock,
    'sold_count', v_sold,
    'profit_cents', v_revenue - v_investment,
    'goal_cents', coalesce(v_goal, 0),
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
-- Atomic sale with server-side cost, sale date and idempotency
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
  p_items jsonb,
  p_sold_at timestamptz default null,
  p_client_mutation_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_sale public.sales;
  v_product public.products;
  v_item jsonb;
  v_qty integer;
  v_unit_price integer;
  v_unit_cost integer;
  v_total integer := 0;
  v_cost integer := 0;
  v_fiado_id uuid;
  v_count integer := greatest(coalesce(p_installments, 1), 1);
  v_base integer;
  v_due date;
  v_sold_at timestamptz := coalesce(p_sold_at, now());
begin
  if not public.has_store_role(p_store_id) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;

  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'sale requires at least one item';
  end if;

  if p_client_mutation_id is not null then
    select * into v_sale
    from public.sales
    where store_id = p_store_id and client_mutation_id = p_client_mutation_id
    limit 1;
    if found then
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
        'installments', v_sale.installments,
        'client_mutation_id', v_sale.client_mutation_id
      );
    end if;
  end if;

  for v_item in select * from jsonb_array_elements(p_items)
  loop
    v_qty := greatest(coalesce((v_item->>'quantity')::integer, 1), 1);
    v_unit_price := coalesce((v_item->>'unit_price_cents')::integer, 0);
    if v_unit_price < 0 then raise exception 'invalid sale price'; end if;
    v_unit_cost := coalesce((v_item->>'unit_cost_cents')::integer, 0);

    if nullif(v_item->>'product_id', '') is not null then
      select * into v_product
      from public.products
      where id = (v_item->>'product_id')::uuid and store_id = p_store_id
      for update;
      if not found then
        raise exception 'product not found: %', v_item->>'product_id';
      end if;
      if v_product.stock_quantity < v_qty then
        raise exception 'insufficient stock for product %', v_product.name;
      end if;
      v_unit_cost := v_product.cost_cents + coalesce(v_product.extra_cost_cents, 0);
    end if;

    v_total := v_total + (v_unit_price * v_qty);
    v_cost := v_cost + (v_unit_cost * v_qty);
  end loop;

  insert into public.sales (
    store_id, customer_id, customer_name, customer_phone, payment_type, status,
    total_cents, cost_cents, sold_at, delivery_type, warranty_days, notes, due_date,
    installments, client_mutation_id
  ) values (
    p_store_id, p_customer_id, coalesce(nullif(p_customer_name, ''), 'Cliente avulso'),
    p_customer_phone, p_payment_type,
    case when p_payment_type = 'FIADO' then 'PENDING' else 'COMPLETED' end,
    v_total, v_cost, v_sold_at, coalesce(p_delivery_type, 'pickup'),
    coalesce(p_warranty_days, 0), coalesce(p_notes, ''), p_due_date, v_count,
    p_client_mutation_id
  )
  on conflict (store_id, client_mutation_id) where client_mutation_id is not null do nothing
  returning * into v_sale;

  if v_sale.id is null then
    select * into v_sale from public.sales
    where store_id = p_store_id and client_mutation_id = p_client_mutation_id limit 1;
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
      'installments', v_sale.installments,
      'client_mutation_id', v_sale.client_mutation_id
    );
  end if;

  for v_item in select * from jsonb_array_elements(p_items)
  loop
    v_qty := greatest(coalesce((v_item->>'quantity')::integer, 1), 1);
    v_unit_price := coalesce((v_item->>'unit_price_cents')::integer, 0);
    v_unit_cost := coalesce((v_item->>'unit_cost_cents')::integer, 0);

    if nullif(v_item->>'product_id', '') is not null then
      select * into v_product
      from public.products
      where id = (v_item->>'product_id')::uuid and store_id = p_store_id;
      v_unit_cost := v_product.cost_cents + coalesce(v_product.extra_cost_cents, 0);
    end if;

    insert into public.sale_items (
      sale_id, product_id, product_name, quantity, unit_price_cents, unit_cost_cents, image_url
    ) values (
      v_sale.id,
      nullif(v_item->>'product_id', '')::uuid,
      coalesce(v_item->>'product_name', 'Produto'),
      v_qty, v_unit_price, v_unit_cost, v_item->>'image_url'
    );

    if nullif(v_item->>'product_id', '') is not null then
      update public.products
      set stock_quantity = stock_quantity - v_qty,
          status = case when stock_quantity - v_qty <= 0 then 'SOLD' else status end,
          updated_at = now()
      where id = (v_item->>'product_id')::uuid and store_id = p_store_id;

      insert into public.inventory_movements (
        store_id, product_id, type, quantity, unit_cost_cents, reason, reference_type, reference_id
      ) values (
        p_store_id, (v_item->>'product_id')::uuid, 'SALE', -v_qty, v_unit_cost,
        'Venda', 'sale', v_sale.id::text
      );
    end if;
  end loop;

  if p_payment_type = 'FIADO' then
    insert into public.fiados (
      store_id, customer_id, customer_name, customer_phone, total_cents, paid_cents,
      status, description, sale_id, client_mutation_id
    ) values (
      p_store_id, p_customer_id, v_sale.customer_name, p_customer_phone, v_total, 0,
      'OPEN',
      (select string_agg(product_name, ', ') from public.sale_items where sale_id = v_sale.id),
      v_sale.id, p_client_mutation_id
    ) returning id into v_fiado_id;

    v_base := v_total / v_count;
    for i in 1..v_count loop
      v_due := (coalesce(p_due_date, v_sold_at)::date + ((i - 1) * interval '1 month'))::date;
      insert into public.fiado_installments (fiado_id, number, due_date, amount_cents)
      values (v_fiado_id, i, v_due,
        case when i = v_count then v_total - v_base * (v_count - 1) else v_base end);
    end loop;
  end if;

  insert into public.financial_transactions (
    store_id, type, category, amount_cents, description, reference_type, reference_id, occurred_at
  ) values (
    p_store_id,
    case when p_payment_type = 'FIADO' then 'RECEIVABLE' else 'INCOME' end,
    case when p_payment_type = 'FIADO' then 'fiado_sale' else 'sale' end,
    v_total,
    case when p_payment_type = 'FIADO' then 'Venda fiada' else 'Venda' end,
    'sale', v_sale.id::text, v_sold_at
  );

  if coalesce(p_warranty_days, 0) > 0 then
    insert into public.warranties (
      store_id, customer_name, customer_phone, product_name, starts_at, ends_at, sale_id, terms
    ) values (
      p_store_id, v_sale.customer_name, p_customer_phone,
      (select string_agg(product_name, ', ') from public.sale_items where sale_id = v_sale.id),
      v_sold_at, v_sold_at + make_interval(days => p_warranty_days), v_sale.id,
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
    'installments', v_sale.installments,
    'client_mutation_id', v_sale.client_mutation_id
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Storage ownership policies
-- ---------------------------------------------------------------------------

update storage.buckets
set public = true,
    file_size_limit = 5242880,
    allowed_mime_types = array['image/jpeg','image/png','image/webp','image/gif']
where id in ('product-images','store-assets');

update storage.buckets
set public = false,
    file_size_limit = 20971520,
    allowed_mime_types = array['application/pdf']
where id = 'documents';

drop policy if exists product_images_public_read on storage.objects;
drop policy if exists product_images_write on storage.objects;
drop policy if exists product_images_update on storage.objects;
drop policy if exists product_images_delete on storage.objects;

create policy product_images_public_read on storage.objects
  for select using (bucket_id = 'product-images');

create policy product_images_write on storage.objects
  for insert with check (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  );

create policy product_images_update on storage.objects
  for update using (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  ) with check (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  );

create policy product_images_delete on storage.objects
  for delete using (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  );

drop policy if exists store_assets_public_read on storage.objects;
drop policy if exists store_assets_write on storage.objects;
drop policy if exists store_assets_update on storage.objects;
drop policy if exists store_assets_delete on storage.objects;

create policy store_assets_public_read on storage.objects
  for select using (bucket_id = 'store-assets');

create policy store_assets_write on storage.objects
  for insert with check (
    bucket_id = 'store-assets'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  );

create policy store_assets_update on storage.objects
  for update using (
    bucket_id = 'store-assets'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  ) with check (
    bucket_id = 'store-assets'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  );

create policy store_assets_delete on storage.objects
  for delete using (
    bucket_id = 'store-assets'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  );

drop policy if exists documents_read on storage.objects;
drop policy if exists documents_write on storage.objects;

create policy documents_read on storage.objects
  for select using (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  );

create policy documents_write on storage.objects
  for insert with check (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  );

drop policy if exists documents_update on storage.objects;
create policy documents_update on storage.objects
  for update using (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  ) with check (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  );

drop policy if exists documents_delete on storage.objects;
create policy documents_delete on storage.objects
  for delete using (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.has_store_role(((storage.foldername(name))[1])::uuid)
  );
