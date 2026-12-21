-- Correções de segurança pós-auditoria:
-- 1) RLS subscription-aware (assinatura paga, trial ou cupom válido).
-- 2) RPCs de negócio protegidas por acesso ativo.
-- 3) Coupon precheck sem enumeração de e-mail e com rate limit por IP/código.
-- 4) Ativação de trial após confirmação real de e-mail.
-- 5) Storage privado/operacional alinhado ao acesso ativo.

-- ---------------------------------------------------------------------------
-- Helpers centrais de autorização
-- ---------------------------------------------------------------------------

create or replace function public.try_uuid(p_value text)
returns uuid
language plpgsql
immutable
set search_path = public
as $$
begin
  if p_value is null
     or p_value !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return null;
  end if;
  return p_value::uuid;
end;
$$;

revoke all on function public.try_uuid(text) from public;
revoke all on function public.try_uuid(text) from anon;
grant execute on function public.try_uuid(text) to authenticated, service_role;

create or replace function public.store_has_active_subscription(p_store_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.subscriptions s
    where s.store_id = p_store_id
      and s.status in ('active', 'trialing', 'past_due')
      and (s.current_period_end is null or s.current_period_end > now())
  );
$$;

revoke all on function public.store_has_active_subscription(uuid) from public;
revoke all on function public.store_has_active_subscription(uuid) from anon;
grant execute on function public.store_has_active_subscription(uuid) to authenticated, service_role;

create or replace function public.session_has_active_subscription()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.store_members sm
    join public.subscriptions s on s.store_id = sm.store_id
    where sm.user_id = auth.uid()
      and s.status in ('active', 'trialing', 'past_due')
      and (s.current_period_end is null or s.current_period_end > now())
  );
$$;

revoke all on function public.session_has_active_subscription() from public;
revoke all on function public.session_has_active_subscription() from anon;
grant execute on function public.session_has_active_subscription() to authenticated, service_role;

create or replace function public.store_access_allowed(
  p_store_id uuid,
  p_roles text[] default null
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_platform_admin()
    or (
      public.has_store_role(p_store_id, p_roles)
      and public.store_has_active_subscription(p_store_id)
    );
$$;

revoke all on function public.store_access_allowed(uuid, text[]) from public;
revoke all on function public.store_access_allowed(uuid, text[]) from anon;
grant execute on function public.store_access_allowed(uuid, text[]) to authenticated, service_role;

create or replace function public.consume_rate_limit(
  p_key text,
  p_limit integer
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
  v_window timestamptz := date_trunc('hour', now());
begin
  insert into public.rate_limits (key, window_start, count)
  values (p_key, v_window, 1)
  on conflict (key, window_start) do update
    set count = public.rate_limits.count + 1
  returning count into v_count;
  return v_count <= p_limit;
end;
$$;

revoke all on function public.consume_rate_limit(text, integer) from public;
revoke all on function public.consume_rate_limit(text, integer) from anon;
revoke all on function public.consume_rate_limit(text, integer) from authenticated;
grant execute on function public.consume_rate_limit(text, integer) to service_role;

create or replace function public.request_client_ip()
returns text
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_headers jsonb;
begin
  begin
    v_headers := coalesce(nullif(current_setting('request.headers', true), '')::jsonb, '{}'::jsonb);
  exception when others then
    v_headers := '{}'::jsonb;
  end;
  return coalesce(
    nullif(split_part(coalesce(v_headers->>'x-forwarded-for', ''), ',', 1), ''),
    nullif(v_headers->>'cf-connecting-ip', ''),
    nullif(v_headers->>'x-real-ip', ''),
    'unknown'
  );
end;
$$;

revoke all on function public.request_client_ip() from public;
revoke all on function public.request_client_ip() from anon;
revoke all on function public.request_client_ip() from authenticated;
grant execute on function public.request_client_ip() to service_role;

-- ---------------------------------------------------------------------------
-- RLS: 29 políticas principais passam a exigir acesso ativo
-- ---------------------------------------------------------------------------

do $$
declare
  t text;
begin
  foreach t in array array[
    'products', 'customers', 'fiados', 'sales', 'service_orders', 'warranties',
    'documents', 'financial_transactions', 'inventory_movements', 'radar_searches',
    'search_runs', 'opportunities', 'ai_generations', 'ai_messages', 'ai_usage',
    'imei_queries', 'notifications', 'referrals'
  ]
  loop
    execute format('drop policy if exists %I_select on public.%I', t, t);
    execute format(
      'create policy %I_select on public.%I for select using (public.store_access_allowed(store_id))',
      t, t
    );

    execute format('drop policy if exists %I_write on public.%I', t, t);
    execute format(
      'create policy %I_write on public.%I for all using ('
      'public.store_access_allowed(store_id, array[''owner'',''manager'',''seller'',''finance''])) '
      'with check ('
      'public.store_access_allowed(store_id, array[''owner'',''manager'',''seller'',''finance'']))',
      t, t
    );
  end loop;
end $$;

drop policy if exists business_goals_select on public.business_goals;
create policy business_goals_select on public.business_goals
  for select using (public.store_access_allowed(store_id));

drop policy if exists business_goals_write on public.business_goals;
create policy business_goals_write on public.business_goals
  for all using (
    public.store_access_allowed(store_id, array['owner', 'manager', 'finance'])
  ) with check (
    public.store_access_allowed(store_id, array['owner', 'manager', 'finance'])
  );

drop policy if exists sale_items_select on public.sale_items;
create policy sale_items_select on public.sale_items
  for select using (
    exists (
      select 1 from public.sales s
      where s.id = sale_items.sale_id
        and public.store_access_allowed(s.store_id)
    )
  );

drop policy if exists sale_items_write on public.sale_items;
create policy sale_items_write on public.sale_items
  for all using (
    exists (
      select 1 from public.sales s
      where s.id = sale_items.sale_id
        and public.store_access_allowed(s.store_id)
    )
  ) with check (
    exists (
      select 1 from public.sales s
      where s.id = sale_items.sale_id
        and public.store_access_allowed(s.store_id)
    )
  );

drop policy if exists fiado_installments_select on public.fiado_installments;
create policy fiado_installments_select on public.fiado_installments
  for select using (
    exists (
      select 1 from public.fiados f
      where f.id = fiado_installments.fiado_id
        and public.store_access_allowed(f.store_id)
    )
  );

drop policy if exists fiado_installments_write on public.fiado_installments;
create policy fiado_installments_write on public.fiado_installments
  for all using (
    exists (
      select 1 from public.fiados f
      where f.id = fiado_installments.fiado_id
        and public.store_access_allowed(f.store_id)
    )
  ) with check (
    exists (
      select 1 from public.fiados f
      where f.id = fiado_installments.fiado_id
        and public.store_access_allowed(f.store_id)
    )
  );

drop policy if exists store_photos_member_read on public.store_photos;
create policy store_photos_member_read on public.store_photos
  for select using (public.store_access_allowed(store_id));

drop policy if exists store_photos_write on public.store_photos;
create policy store_photos_write on public.store_photos
  for all using (
    public.store_access_allowed(store_id, array['owner', 'manager'])
  ) with check (
    public.store_access_allowed(store_id, array['owner', 'manager'])
  );

drop policy if exists marketplace_listings_write on public.marketplace_listings;
create policy marketplace_listings_write on public.marketplace_listings
  for all using (
    public.store_access_allowed(store_id, array['owner', 'manager', 'seller'])
  ) with check (
    public.store_access_allowed(store_id, array['owner', 'manager', 'seller'])
  );

drop policy if exists marketplace_public_read on public.marketplace_listings;
create policy marketplace_public_read on public.marketplace_listings
  for select to authenticated using (
    status = 'PUBLISHED'
    and (
      public.is_platform_admin()
      or public.session_has_active_subscription()
    )
  );

drop policy if exists app_settings_read on public.app_settings;
create policy app_settings_read on public.app_settings
  for select using (public.is_platform_admin());

-- Storage operacional: escrita/leitura privada exigem acesso ativo da loja.
drop policy if exists product_images_write on storage.objects;
create policy product_images_write on storage.objects
  for insert with check (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists product_images_update on storage.objects;
create policy product_images_update on storage.objects
  for update using (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  ) with check (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists product_images_delete on storage.objects;
create policy product_images_delete on storage.objects
  for delete using (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists store_assets_write on storage.objects;
create policy store_assets_write on storage.objects
  for insert with check (
    bucket_id = 'store-assets'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists store_assets_update on storage.objects;
create policy store_assets_update on storage.objects
  for update using (
    bucket_id = 'store-assets'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  ) with check (
    bucket_id = 'store-assets'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists store_assets_delete on storage.objects;
create policy store_assets_delete on storage.objects
  for delete using (
    bucket_id = 'store-assets'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists documents_read on storage.objects;
create policy documents_read on storage.objects
  for select using (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists documents_write on storage.objects;
create policy documents_write on storage.objects
  for insert with check (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists documents_update on storage.objects;
create policy documents_update on storage.objects
  for update using (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  ) with check (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists documents_delete on storage.objects;
create policy documents_delete on storage.objects
  for delete using (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
  );

-- ---------------------------------------------------------------------------
-- RPCs de negócio: centralizar a checagem de acesso ativo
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
  if not public.store_access_allowed(p_store_id) then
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
  if not public.store_access_allowed(p_store_id, array['owner', 'manager', 'finance']) then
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
  if not public.store_access_allowed(p_store_id) then
    raise exception 'not allowed';
  end if;
  select goal_cents into v_goal
  from public.business_goals
  where store_id = p_store_id and year = p_year and month = p_month;
  return coalesce(v_goal, 0);
end;
$$;

drop function if exists public.create_sale(
  uuid, uuid, text, text, text, text, integer, text, timestamptz, integer, jsonb
);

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
  if not public.store_access_allowed(p_store_id) then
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
  if not public.store_access_allowed(p_store_id) then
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

create or replace function public.import_opportunity_as_product(
  p_opportunity_id uuid,
  p_cost_cents integer default 0,
  p_price_cents integer default 0
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_opportunity public.opportunities;
  v_product_id uuid;
begin
  select * into v_opportunity
  from public.opportunities
  where id = p_opportunity_id;

  if not found then raise exception 'opportunity not found'; end if;
  if not public.store_access_allowed(v_opportunity.store_id, array['owner', 'manager', 'seller']) then
    raise exception 'not allowed';
  end if;

  insert into public.products (
    store_id, name, description, image_url, cost_cents, price_cents,
    stock_quantity, status, condition
  ) values (
    v_opportunity.store_id,
    v_opportunity.title,
    v_opportunity.description,
    v_opportunity.image_url,
    greatest(coalesce(p_cost_cents, 0), 0),
    greatest(coalesce(nullif(p_price_cents, 0), v_opportunity.price_cents), 0),
    1,
    'AVAILABLE',
    'Usado'
  ) returning id into v_product_id;

  update public.opportunities
  set status = 'SAVED'
  where id = p_opportunity_id;

  return v_product_id;
end;
$$;

create or replace function public.marketplace_feed(
  p_limit integer default 60,
  p_offset integer default 0
)
returns table (
  id uuid,
  product_id uuid,
  title text,
  description text,
  price_cents integer,
  condition text,
  image_url text,
  store_id uuid,
  store_name text,
  store_slug text,
  city text,
  state text,
  whatsapp text,
  published_at timestamptz,
  is_mine boolean
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then raise exception 'not authenticated'; end if;
  if not public.is_platform_admin() and not public.session_has_active_subscription() then
    raise exception 'subscription required';
  end if;

  return query
  select
    l.id,
    l.product_id,
    l.title,
    l.description,
    l.price_cents,
    coalesce(p.condition, 'Usado') as condition,
    p.image_url,
    s.id,
    s.name,
    s.slug,
    s.city,
    s.state,
    s.whatsapp,
    l.published_at,
    exists (
      select 1 from public.store_members m
      where m.store_id = l.store_id and m.user_id = auth.uid()
    ) as is_mine
  from public.marketplace_listings l
  join public.products p on p.id = l.product_id and p.deleted_at is null
  join public.stores s on s.id = l.store_id and s.deleted_at is null
  where l.status = 'PUBLISHED'
  order by l.published_at desc nulls last, l.created_at desc
  limit greatest(1, least(coalesce(p_limit, 60), 100))
  offset greatest(coalesce(p_offset, 0), 0);
end;
$$;

create or replace function public.publish_marketplace_listing(
  p_product_id uuid,
  p_price_cents integer,
  p_description text default ''
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_product public.products;
  v_limit integer;
  v_active integer;
  v_id uuid;
begin
  select * into v_product
  from public.products
  where id = p_product_id and deleted_at is null;

  if not found then raise exception 'product not found'; end if;
  if not public.store_access_allowed(v_product.store_id, array['owner', 'manager', 'seller']) then
    raise exception 'not allowed';
  end if;
  if not public.marketplace_has_terms() then
    raise exception 'marketplace terms not accepted';
  end if;

  select coalesce((pl.limits->>'listings')::integer, 0) into v_limit
  from public.subscriptions s
  join public.plans pl on pl.id = s.plan_id
  where s.store_id = v_product.store_id
    and s.status in ('active', 'trialing', 'past_due')
    and (s.current_period_end is null or s.current_period_end > now())
  order by s.created_at desc
  limit 1;

  v_limit := coalesce(v_limit, 0);
  if v_limit <= 0 then
    raise exception 'marketplace not available on current plan';
  end if;

  select count(*) into v_active
  from public.marketplace_listings
  where store_id = v_product.store_id
    and status = 'PUBLISHED'
    and (product_id is distinct from p_product_id);

  if v_active >= v_limit then
    raise exception 'marketplace listing limit reached';
  end if;

  insert into public.marketplace_listings (
    store_id, product_id, source, title, description, price_cents, status, published_at
  ) values (
    v_product.store_id, p_product_id, 'HALMEX', v_product.name,
    coalesce(nullif(p_description, ''), v_product.description),
    greatest(coalesce(p_price_cents, v_product.price_cents), 0),
    'PUBLISHED', now()
  )
  on conflict (store_id, product_id) where product_id is not null do update
    set title = excluded.title,
        description = excluded.description,
        price_cents = excluded.price_cents,
        status = 'PUBLISHED',
        published_at = now(),
        updated_at = now()
  returning id into v_id;

  return v_id;
end;
$$;

create or replace function public.unpublish_marketplace_listing(p_listing_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_store uuid;
begin
  select store_id into v_store
  from public.marketplace_listings
  where id = p_listing_id;

  if v_store is null then raise exception 'listing not found'; end if;
  if not public.store_access_allowed(v_store, array['owner', 'manager', 'seller']) then
    raise exception 'not allowed';
  end if;

  update public.marketplace_listings
  set status = 'PAUSED', updated_at = now()
  where id = p_listing_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- coupon_precheck: sem enumeração de e-mail e com rate limit por IP/código
-- ---------------------------------------------------------------------------

create or replace function public.coupon_precheck(
  p_code text,
  p_email text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text := public.coupon_normalize_code(p_code);
  v_coupon public.coupons;
  v_ip text;
  v_effective text;
  v_reason text;
  v_message text;
begin
  v_ip := public.request_client_ip();
  if not public.consume_rate_limit('coupon_precheck_ip:' || md5(v_ip), 30) then
    return jsonb_build_object(
      'valid', false,
      'reason', 'rate_limited',
      'message', 'Muitas tentativas. Aguarde alguns minutos e tente novamente.'
    );
  end if;

  if v_code = '' or char_length(v_code) < 4 or char_length(v_code) > 32
     or v_code !~ '^[A-Z0-9_-]+$' then
    return jsonb_build_object(
      'valid', false,
      'reason', 'invalid_code',
      'message', 'Informe um código de cupom válido.'
    );
  end if;

  if not public.consume_rate_limit('coupon_precheck_code:' || md5(v_code), 500) then
    return jsonb_build_object(
      'valid', false,
      'reason', 'rate_limited',
      'message', 'Muitas tentativas. Aguarde alguns minutos e tente novamente.'
    );
  end if;

  select * into v_coupon
  from public.coupons c
  where c.code = v_code
  limit 1;

  if not found then
    return jsonb_build_object(
      'valid', false,
      'reason', 'not_found',
      'message', 'Cupom não encontrado.'
    );
  end if;

  v_effective := public.coupon_effective_status(v_coupon.status, v_coupon.valid_until, v_coupon.valid_from);

  if v_effective = 'canceled' then
    v_reason := 'canceled';
    v_message := 'Este cupom foi cancelado.';
  elsif v_effective = 'paused' then
    v_reason := 'paused';
    v_message := 'Este cupom está pausado no momento.';
  elsif v_effective = 'expired' or v_coupon.valid_until <= now() then
    v_reason := 'expired';
    v_message := 'Este cupom expirou.';
  elsif v_coupon.valid_from > now() then
    v_reason := 'not_started';
    v_message := 'Este cupom ainda não está válido.';
  elsif v_coupon.redemptions_count >= v_coupon.max_redemptions then
    v_reason := 'limit_reached';
    v_message := 'Este cupom já atingiu o limite de resgates.';
  end if;

  if v_reason is not null then
    return jsonb_build_object(
      'valid', false,
      'reason', v_reason,
      'message', v_message,
      'code', v_coupon.code,
      'campaign_name', v_coupon.campaign_name,
      'duration_days', v_coupon.duration_days,
      'valid_from', v_coupon.valid_from,
      'valid_until', v_coupon.valid_until,
      'remaining_redemptions', greatest(v_coupon.max_redemptions - v_coupon.redemptions_count, 0)
    );
  end if;

  return jsonb_build_object(
    'valid', true,
    'reason', null,
    'message', 'Cupom válido!',
    'code', v_coupon.code,
    'campaign_name', v_coupon.campaign_name,
    'duration_days', v_coupon.duration_days,
    'valid_from', v_coupon.valid_from,
    'valid_until', v_coupon.valid_until,
    'remaining_redemptions', greatest(v_coupon.max_redemptions - v_coupon.redemptions_count, 0)
  );
end;
$$;

revoke all on function public.coupon_precheck(text, text) from public;
revoke all on function public.coupon_precheck(text, text) from anon;
revoke all on function public.coupon_precheck(text, text) from authenticated;
grant execute on function public.coupon_precheck(text, text) to anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Trial: ativação somente após confirmação real do e-mail
-- ---------------------------------------------------------------------------

create or replace function public.activate_trial_account(p_store_name text default null)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_user record;
  v_name text;
  v_result jsonb;
  v_ip text;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  select u.id, u.email, u.email_confirmed_at, u.raw_user_meta_data as meta
  into v_user
  from auth.users u
  where u.id = v_uid;
  if not found then
    raise exception 'user_not_found' using errcode = 'P0001';
  end if;
  if v_user.email_confirmed_at is null then
    raise exception 'email_not_confirmed' using errcode = 'P0001';
  end if;

  v_ip := public.request_client_ip();
  if not public.consume_rate_limit('trial_activate_ip:' || md5(v_ip), 20) then
    raise exception 'too_many_attempts' using errcode = 'P0001';
  end if;

  v_name := coalesce(
    nullif(btrim(coalesce(p_store_name, '')), ''),
    nullif(btrim(v_user.meta->>'store_name'), ''),
    nullif(btrim(v_user.meta->>'name'), ''),
    'Minha loja'
  );
  if char_length(v_name) < 2 then v_name := 'Minha loja'; end if;
  if char_length(v_name) > 80 then v_name := left(v_name, 80); end if;

  v_result := public.provision_trial_signup(v_uid, v_name);

  perform public.coupon_audit(
    v_uid,
    'trial_activate',
    'subscription',
    v_result->>'subscription_id',
    null,
    v_result,
    null
  );

  return v_result || jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.activate_trial_account(text) from public;
revoke all on function public.activate_trial_account(text) from anon;
grant execute on function public.activate_trial_account(text) to authenticated, service_role;

comment on function public.store_access_allowed(uuid, text[]) is
  'Autorização centralizada: admin, vínculo/papel na loja e assinatura/concessão ativa no período.';
comment on function public.activate_trial_account(text) is
  'Ativa o teste gratuito de 3 dias apenas para usuário autenticado com e-mail confirmado e sem loja/assinatura.';
comment on function public.coupon_precheck(text, text) is
  'Valida código de cupom sem expor existência de e-mail; rate limit por IP e por código.';
