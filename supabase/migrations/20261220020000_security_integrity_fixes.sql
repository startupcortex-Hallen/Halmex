-- Correcoes de seguranca (P0) e integridade (P1) identificadas na auditoria.
--
-- P0:
--   * vip_suppliers_has_access volta a exigir compra de producao.
--   * app_settings deixa de ser legivel por anonimos/usuarios.
--   * storage: cast seguro de pasta (corrige upload de propostas em proposals/<uid>).
--   * marketplace_listings: escrita apenas via RPC e leitura publica restrita a logados.
-- P1:
--   * RLS por papel + assinatura ativa; vendas/financeiro somente via RPC.
--   * create_sale: valida tipo de pagamento, cliente da loja, estoque agregado e assinatura.
--   * consume_quota/my_usage: exige assinatura dentro do periodo.
--   * academy_reviews: trigger protege status/course_id/user_id (moderacao).
--   * pending_signups: coluna password_token para definir senha com segredo do checkout.
--   * publish_marketplace_listing: periodo da assinatura validado.

-- ---------------------------------------------------------------------------
-- 1) Helpers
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
grant execute on function public.try_uuid(text) to anon, authenticated, service_role;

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

-- ---------------------------------------------------------------------------
-- 2) P0 — VIP suppliers: compra apenas de producao
-- ---------------------------------------------------------------------------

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
      select 1
      from public.vip_supplier_purchases
      where user_id = auth.uid()
        and status = 'approved'
        and provider in ('infinitepay', 'mercadopago')
        and environment = 'production'
        and paid_at is not null
    );
$$;

comment on function public.vip_suppliers_has_access() is
  'Lista VIP liberada para admin, modo gratuito ou compra aprovada em producao.';

-- ---------------------------------------------------------------------------
-- 3) P0 — app_settings somente para administradores
-- ---------------------------------------------------------------------------

drop policy if exists app_settings_read on public.app_settings;
create policy app_settings_read on public.app_settings
  for select using (public.is_platform_admin());

-- ---------------------------------------------------------------------------
-- 4) P0 — Marketplace: leitura publica so autenticada; escrita so via RPC
-- ---------------------------------------------------------------------------

drop policy if exists marketplace_public_read on public.marketplace_listings;
create policy marketplace_public_read on public.marketplace_listings
  for select to authenticated using (status = 'PUBLISHED');

drop policy if exists marketplace_listings_write on public.marketplace_listings;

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
  if not public.has_store_role(v_product.store_id, array['owner','manager','seller']) and not public.is_platform_admin() then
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

-- ---------------------------------------------------------------------------
-- 5) P0 — Storage: cast seguro de pasta + upload de propostas
-- ---------------------------------------------------------------------------

drop policy if exists product_images_write on storage.objects;
create policy product_images_write on storage.objects
  for insert with check (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and (
      public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
      or (
        (storage.foldername(name))[1] = 'proposals'
        and (storage.foldername(name))[2] = auth.uid()::text
      )
    )
  );

drop policy if exists product_images_update on storage.objects;
create policy product_images_update on storage.objects
  for update using (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and (
      public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
      or (
        (storage.foldername(name))[1] = 'proposals'
        and (storage.foldername(name))[2] = auth.uid()::text
      )
    )
  ) with check (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and (
      public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
      or (
        (storage.foldername(name))[1] = 'proposals'
        and (storage.foldername(name))[2] = auth.uid()::text
      )
    )
  );

drop policy if exists product_images_delete on storage.objects;
create policy product_images_delete on storage.objects
  for delete using (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and (
      public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
      or (
        (storage.foldername(name))[1] = 'proposals'
        and (storage.foldername(name))[2] = auth.uid()::text
      )
    )
  );

drop policy if exists store_assets_write on storage.objects;
create policy store_assets_write on storage.objects
  for insert with check (
    bucket_id = 'store-assets'
    and auth.role() = 'authenticated'
    and public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists store_assets_update on storage.objects;
create policy store_assets_update on storage.objects
  for update using (
    bucket_id = 'store-assets'
    and auth.role() = 'authenticated'
    and public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
  ) with check (
    bucket_id = 'store-assets'
    and auth.role() = 'authenticated'
    and public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists store_assets_delete on storage.objects;
create policy store_assets_delete on storage.objects
  for delete using (
    bucket_id = 'store-assets'
    and auth.role() = 'authenticated'
    and public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists documents_read on storage.objects;
create policy documents_read on storage.objects
  for select using (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists documents_write on storage.objects;
create policy documents_write on storage.objects
  for insert with check (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists documents_update on storage.objects;
create policy documents_update on storage.objects
  for update using (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
  ) with check (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
  );

drop policy if exists documents_delete on storage.objects;
create policy documents_delete on storage.objects
  for delete using (
    bucket_id = 'documents'
    and auth.role() = 'authenticated'
    and public.has_store_role(public.try_uuid((storage.foldername(name))[1]))
  );

-- ---------------------------------------------------------------------------
-- 6) P1 — RLS por papel e assinatura ativa
-- ---------------------------------------------------------------------------

-- 6.1 Tabelas mantidas apenas por RPCs/backend (somente leitura no cliente).
do $$
declare
  t text;
begin
  foreach t in array array[
    'inventory_movements', 'sales', 'financial_transactions', 'search_runs',
    'ai_usage', 'imei_queries', 'referrals'
  ]
  loop
    execute format('drop policy if exists %I_write on public.%I', t, t);
  end loop;
end $$;

drop policy if exists sale_items_write on public.sale_items;

-- 6.2 Notificações: membros so marcam como lidas; criacao fica com RPCs/backend.
drop policy if exists notifications_write on public.notifications;
drop policy if exists notifications_update on public.notifications;
create policy notifications_update on public.notifications
  for update using (public.has_store_role(store_id) or public.is_platform_admin())
  with check (public.has_store_role(store_id) or public.is_platform_admin());

-- 6.3 Produtos: escrita exige assinatura ativa.
-- Mantem os mesmos papeis aceitos antes (owner/manager/seller/finance) para
-- nao remover acesso de usuarios legitimos que ja usam o papel finance.
drop policy if exists products_write on public.products;
create policy products_write on public.products
  for all using (
    public.is_platform_admin()
    or (
      public.has_store_role(store_id, array['owner', 'manager', 'seller', 'finance'])
      and public.store_has_active_subscription(store_id)
    )
  ) with check (
    public.is_platform_admin()
    or (
      public.has_store_role(store_id, array['owner', 'manager', 'seller', 'finance'])
      and public.store_has_active_subscription(store_id)
    )
  );

-- 6.4 Demais tabelas operacionais: papeis operacionais + assinatura ativa.
do $$
declare
  t text;
begin
  foreach t in array array[
    'customers', 'fiados', 'service_orders', 'warranties', 'documents',
    'radar_searches', 'opportunities', 'ai_generations', 'ai_messages'
  ]
  loop
    execute format('drop policy if exists %I_write on public.%I', t, t);
    execute format(
      'create policy %I_write on public.%I for all using ('
      'public.is_platform_admin() or ('
      'public.has_store_role(store_id, array[''owner'',''manager'',''seller'',''finance'']) '
      'and public.store_has_active_subscription(store_id))) with check ('
      'public.is_platform_admin() or ('
      'public.has_store_role(store_id, array[''owner'',''manager'',''seller'',''finance'']) '
      'and public.store_has_active_subscription(store_id)))',
      t, t
    );
  end loop;
end $$;

drop policy if exists fiado_installments_write on public.fiado_installments;
create policy fiado_installments_write on public.fiado_installments
  for all using (
    public.is_platform_admin()
    or exists (
      select 1 from public.fiados f
      where f.id = fiado_installments.fiado_id
        and public.has_store_role(f.store_id, array['owner','manager','seller','finance'])
        and public.store_has_active_subscription(f.store_id)
    )
  ) with check (
    public.is_platform_admin()
    or exists (
      select 1 from public.fiados f
      where f.id = fiado_installments.fiado_id
        and public.has_store_role(f.store_id, array['owner','manager','seller','finance'])
        and public.store_has_active_subscription(f.store_id)
    )
  );

drop policy if exists store_photos_write on public.store_photos;
create policy store_photos_write on public.store_photos
  for all using (
    public.is_platform_admin()
    or (
      public.has_store_role(store_id, array['owner', 'manager'])
      and public.store_has_active_subscription(store_id)
    )
  ) with check (
    public.is_platform_admin()
    or (
      public.has_store_role(store_id, array['owner', 'manager'])
      and public.store_has_active_subscription(store_id)
    )
  );

-- ---------------------------------------------------------------------------
-- 7) P1 — create_sale: validacoes, estoque agregado e assinatura
-- ---------------------------------------------------------------------------

-- Remove a sobrecarga antiga (11 argumentos) criada no schema inicial, que
-- ficou ativa ao lado da versao com idempotencia e permitia chamadas inseguras.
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
  v_count integer := least(greatest(coalesce(p_installments, 1), 1), 60);
  v_warranty_days integer := greatest(coalesce(p_warranty_days, 0), 0);
  v_base integer;
  v_due date;
  v_sold_at timestamptz := coalesce(p_sold_at, now());
  v_payment_type text := upper(coalesce(p_payment_type, 'CASH'));
  v_needed record;
begin
  if not public.has_store_role(p_store_id) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;

  if not public.is_platform_admin() and not public.store_has_active_subscription(p_store_id) then
    raise exception 'subscription inactive';
  end if;

  if v_payment_type not in ('CASH', 'FIADO', 'CASH_AND_TRADE') then
    raise exception 'invalid payment type';
  end if;

  if p_customer_id is not null and not exists (
    select 1 from public.customers c
    where c.id = p_customer_id and c.store_id = p_store_id
  ) then
    raise exception 'customer not found';
  end if;

  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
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

  -- Valida estoque agregado por produto (varias linhas do mesmo item).
  for v_needed in
    select
      (item->>'product_id')::uuid as product_id,
      sum(greatest(coalesce((item->>'quantity')::integer, 1), 1)) as quantity
    from jsonb_array_elements(p_items) item
    where nullif(item->>'product_id', '') is not null
    group by 1
  loop
    select * into v_product
    from public.products
    where id = v_needed.product_id and store_id = p_store_id
    for update;
    if not found then
      raise exception 'product not found: %', v_needed.product_id;
    end if;
    if v_product.stock_quantity < v_needed.quantity then
      raise exception 'insufficient stock for product %', v_product.name;
    end if;
  end loop;

  for v_item in select * from jsonb_array_elements(p_items)
  loop
    v_qty := greatest(coalesce((v_item->>'quantity')::integer, 1), 1);
    v_unit_price := coalesce((v_item->>'unit_price_cents')::integer, 0);
    if v_unit_price < 0 then raise exception 'invalid sale price'; end if;
    v_unit_cost := coalesce((v_item->>'unit_cost_cents')::integer, 0);

    if nullif(v_item->>'product_id', '') is not null then
      select * into v_product
      from public.products
      where id = (v_item->>'product_id')::uuid and store_id = p_store_id;
      if not found then
        raise exception 'product not found: %', v_item->>'product_id';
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
    p_customer_phone, v_payment_type,
    case when v_payment_type = 'FIADO' then 'PENDING' else 'COMPLETED' end,
    v_total, v_cost, v_sold_at, coalesce(p_delivery_type, 'pickup'),
    v_warranty_days, coalesce(p_notes, ''), p_due_date, v_count,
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

  if v_payment_type = 'FIADO' then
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
    case when v_payment_type = 'FIADO' then 'RECEIVABLE' else 'INCOME' end,
    case when v_payment_type = 'FIADO' then 'fiado_sale' else 'sale' end,
    v_total,
    case when v_payment_type = 'FIADO' then 'Venda fiada' else 'Venda' end,
    'sale', v_sale.id::text, v_sold_at
  );

  if v_warranty_days > 0 then
    insert into public.warranties (
      store_id, customer_name, customer_phone, product_name, starts_at, ends_at, sale_id, terms
    ) values (
      p_store_id, v_sale.customer_name, p_customer_phone,
      (select string_agg(product_name, ', ') from public.sale_items where sale_id = v_sale.id),
      v_sold_at, v_sold_at + make_interval(days => v_warranty_days), v_sale.id,
      'Garantia de ' || v_warranty_days || ' dias.'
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

revoke all on function public.create_sale(
  uuid, uuid, text, text, text, text, integer, text, timestamptz, integer, jsonb, timestamptz, uuid
) from public;
revoke all on function public.create_sale(
  uuid, uuid, text, text, text, text, integer, text, timestamptz, integer, jsonb, timestamptz, uuid
) from anon;
grant execute on function public.create_sale(
  uuid, uuid, text, text, text, text, integer, text, timestamptz, integer, jsonb, timestamptz, uuid
) to authenticated;

-- ---------------------------------------------------------------------------
-- 8) P1 — Quotas exigem assinatura dentro do periodo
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
  where s.store_id = p_store_id
    and s.status in ('active', 'trialing', 'past_due')
    and (s.current_period_end is null or s.current_period_end > now())
  order by s.created_at desc
  limit 1;

  v_limits := coalesce(v_limits, '{"searches":0,"frequency_minutes":60,"imei_per_month":0,"ai_per_month":0,"ai_chat_per_month":0,"ai_ads_per_month":0,"listings":0}'::jsonb);

  return query
  select 'Busca automática'::text, coalesce(uc.used, 0), coalesce((v_limits->>'searches')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'searches' and uc.period_start = v_period
  union all
  select 'Validador de IMEI', coalesce(uc.used, 0), coalesce((v_limits->>'imei_per_month')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'imei' and uc.period_start = v_period
  union all
  select 'IA de negociação', coalesce(uc.used, 0),
    coalesce((v_limits->>'ai_chat_per_month')::integer, (v_limits->>'ai_per_month')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'ai_chat' and uc.period_start = v_period
  union all
  select 'IA de anúncio', coalesce(uc.used, 0),
    coalesce((v_limits->>'ai_ads_per_month')::integer, (v_limits->>'ai_per_month')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'ai_ads' and uc.period_start = v_period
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
  v_key text := p_feature;
begin
  if not public.has_store_role(p_store_id) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;
  if p_amount is null or p_amount <= 0 then raise exception 'amount must be positive'; end if;

  select p.limits into v_limits
  from public.subscriptions s
  join public.plans p on p.id = s.plan_id
  where s.store_id = p_store_id
    and s.status in ('active', 'trialing', 'past_due')
    and (s.current_period_end is null or s.current_period_end > now())
  order by s.created_at desc
  limit 1;

  if v_limits is null then
    -- Mantem a mensagem usada pelo modulo de cupons (mesma semantica).
    raise exception 'subscription required';
  end if;

  v_limit := case
    when p_feature = 'searches' then coalesce((v_limits->>'searches')::integer, 1)
    when p_feature = 'imei' then coalesce((v_limits->>'imei_per_month')::integer, 0)
    when p_feature = 'ai_chat' then coalesce((v_limits->>'ai_chat_per_month')::integer, (v_limits->>'ai_per_month')::integer, 0)
    when p_feature = 'ai_ads' then coalesce((v_limits->>'ai_ads_per_month')::integer, (v_limits->>'ai_per_month')::integer, 0)
    when p_feature = 'ai' then coalesce((v_limits->>'ai_per_month')::integer, 0)
    when p_feature = 'listings' then coalesce((v_limits->>'listings')::integer, 0)
    else 0
  end;

  if v_limit <= 0 then
    raise exception 'feature not available on current plan';
  end if;

  insert into public.usage_counters (store_id, feature, period_start, used, limit_value)
  values (p_store_id, v_key, v_period, p_amount, v_limit)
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
  values (p_store_id, v_key, p_amount);

  return jsonb_build_object('feature', v_key, 'used', v_used, 'limit', v_limit);
end;
$$;

-- ---------------------------------------------------------------------------
-- 9) P1 — Academy reviews: moderacao protegida
-- ---------------------------------------------------------------------------

create or replace function public.protect_academy_review_fields()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role text := coalesce(auth.role(), '');
  v_manager boolean := false;
begin
  if v_role in ('', 'service_role') or public.is_platform_admin() then
    return new;
  end if;

  if tg_op = 'INSERT' then
    v_manager := new.course_id is not null and public.academy_manages_course(new.course_id);
    if not v_manager then
      new.status := 'published';
    end if;
    return new;
  end if;

  v_manager := old.course_id is not null and public.academy_manages_course(old.course_id);
  if v_manager then
    return new;
  end if;

  -- Aluno so pode editar nota/comentario da propria avaliacao.
  new.status := old.status;
  new.course_id := old.course_id;
  new.user_id := old.user_id;
  return new;
end;
$$;

revoke all on function public.protect_academy_review_fields() from public;

drop trigger if exists protect_academy_review_fields on public.academy_reviews;
create trigger protect_academy_review_fields
  before insert or update on public.academy_reviews
  for each row execute function public.protect_academy_review_fields();

-- ---------------------------------------------------------------------------
-- 10) P0 — pending_signups: token secreto para definir a senha
-- ---------------------------------------------------------------------------

alter table public.pending_signups
  add column if not exists password_token text;
