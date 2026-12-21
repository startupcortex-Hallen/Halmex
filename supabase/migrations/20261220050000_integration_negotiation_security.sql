-- Integracao pos-deploy: negociacao + endurecimento de escrita.
-- Aplicada DEPOIS de 20261220030000 (cupons) e 20261220040000 (RLS/email/trial),
-- tanto em producao quanto em instancias novas. Preserva o modelo de acesso de
-- 20261220040000 (store_access_allowed / session_has_active_subscription) e o
-- modulo de cupons; adiciona apenas os recortes de negociacao e hardening.

-- ---------------------------------------------------------------------------
-- 1) VIP suppliers: compra apenas de producao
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
-- 2) Marketplace feed + storage + hardening de escrita
-- ---------------------------------------------------------------------------

-- ---------------------------------------------------------------------------
-- Marketplace feed: acesso ativo (040000) + campos de negociacao + is_mine
-- ---------------------------------------------------------------------------

drop function if exists public.marketplace_feed(integer, integer);

create function public.marketplace_feed(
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
  image_urls jsonb,
  store_id uuid,
  store_name text,
  store_slug text,
  city text,
  state text,
  whatsapp text,
  published_at timestamptz,
  is_mine boolean,
  negotiation_mode text,
  trade_min_cash_cents integer,
  trade_accept_same_category boolean,
  trade_accept_other_categories boolean,
  trade_accepted_categories jsonb,
  trade_accept_custom_proposals boolean,
  trade_notes text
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
    coalesce(p.image_urls, '[]'::jsonb) as image_urls,
    s.id,
    s.name,
    s.slug,
    s.city,
    s.state,
    s.whatsapp,
    l.published_at,
    public.has_store_role(l.store_id) as is_mine,
    p.negotiation_mode,
    p.trade_min_cash_cents,
    p.trade_accept_same_category,
    p.trade_accept_other_categories,
    coalesce(p.trade_accepted_categories, '[]'::jsonb),
    p.trade_accept_custom_proposals,
    p.trade_notes
  from public.marketplace_listings l
  join public.products p on p.id = l.product_id and p.deleted_at is null
  join public.stores s on s.id = l.store_id and s.deleted_at is null
  where l.status = 'PUBLISHED'
  order by l.published_at desc nulls last, l.created_at desc
  limit greatest(1, least(coalesce(p_limit, 60), 100))
  offset greatest(coalesce(p_offset, 0), 0);
end;
$$;

revoke all on function public.marketplace_feed(integer, integer) from public;
revoke all on function public.marketplace_feed(integer, integer) from anon;
grant execute on function public.marketplace_feed(integer, integer) to authenticated;

-- ---------------------------------------------------------------------------
-- Storage product-images: lojas com acesso ativo OR fotos de propostas
-- ---------------------------------------------------------------------------

drop policy if exists product_images_write on storage.objects;
create policy product_images_write on storage.objects
  for insert with check (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and (
      public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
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
      public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
      or (
        (storage.foldername(name))[1] = 'proposals'
        and (storage.foldername(name))[2] = auth.uid()::text
      )
    )
  ) with check (
    bucket_id = 'product-images'
    and auth.role() = 'authenticated'
    and (
      public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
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
      public.store_access_allowed(public.try_uuid((storage.foldername(name))[1]))
      or (
        (storage.foldername(name))[1] = 'proposals'
        and (storage.foldername(name))[2] = auth.uid()::text
      )
    )
  );

-- ---------------------------------------------------------------------------
-- Escrita direta somente onde o app realmente escreve (RLS de 040000 mantida)
-- ---------------------------------------------------------------------------

do $$
declare
  t text;
begin
  foreach t in array array[
    'inventory_movements', 'sales', 'sale_items', 'financial_transactions',
    'search_runs', 'ai_usage', 'imei_queries', 'referrals'
  ]
  loop
    execute format('drop policy if exists %I_write on public.%I', t, t);
  end loop;
end $$;

drop policy if exists marketplace_listings_write on public.marketplace_listings;

drop policy if exists notifications_write on public.notifications;
drop policy if exists notifications_update on public.notifications;
create policy notifications_update on public.notifications
  for update using (public.store_access_allowed(store_id))
  with check (public.store_access_allowed(store_id));

-- ---------------------------------------------------------------------------
-- 3) create_sale: acesso via store_access_allowed + validacoes/estoque agregado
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
  if not public.store_access_allowed(p_store_id) then
    raise exception 'not allowed';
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
-- 4) Academy reviews: moderacao protegida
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
-- 5) pending_signups: token secreto para definir a senha
-- ---------------------------------------------------------------------------

alter table public.pending_signups
  add column if not exists password_token text;
