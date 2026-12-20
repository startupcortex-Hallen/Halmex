-- Negociação de produtos: trocas, torna e propostas entre lojistas.

alter table public.products
  add column if not exists negotiation_mode text not null default 'CASH_ONLY'
    check (negotiation_mode in ('CASH_ONLY', 'TRADE_ONLY', 'TRADE_PLUS_CASH', 'OPEN_TO_OFFERS')),
  add column if not exists trade_min_cash_cents integer not null default 0 check (trade_min_cash_cents >= 0),
  add column if not exists trade_accept_same_category boolean not null default true,
  add column if not exists trade_accept_other_categories boolean not null default true,
  add column if not exists trade_accepted_categories jsonb not null default '[]'::jsonb,
  add column if not exists trade_accept_custom_proposals boolean not null default false,
  add column if not exists trade_notes text not null default '';

create table if not exists public.product_proposals (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  product_title text not null default '',
  product_price_cents integer not null default 0,
  product_image_url text,
  buyer_user_id uuid not null references auth.users(id) on delete cascade,
  buyer_name text not null default '',
  buyer_phone text,
  buyer_email text,
  buyer_store_id uuid references public.stores(id) on delete set null,
  buyer_store_name text not null default '',
  offer_type text not null check (offer_type in ('CASH', 'TRADE', 'TRADE_PLUS_CASH')),
  offered_product_source text,
  offered_product_id uuid references public.products(id) on delete set null,
  offered_product_name text not null default '',
  offered_product_description text not null default '',
  offered_product_category text,
  offered_product_condition text,
  offered_product_estimated_cents integer not null default 0 check (offered_product_estimated_cents >= 0),
  offered_product_image_urls jsonb not null default '[]'::jsonb,
  cash_cents integer not null default 0 check (cash_cents >= 0),
  difference_cents integer not null default 0,
  message text not null default '',
  status text not null default 'PENDING'
    check (status in ('PENDING', 'ACCEPTED', 'REJECTED', 'CANCELED')),
  response_message text not null default '',
  responded_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_product_proposals_store
  on public.product_proposals(store_id, created_at desc);
create index if not exists idx_product_proposals_buyer
  on public.product_proposals(buyer_user_id, created_at desc);
create index if not exists idx_product_proposals_product
  on public.product_proposals(product_id, created_at desc);
create index if not exists idx_product_proposals_status
  on public.product_proposals(status);

drop trigger if exists set_updated_at on public.product_proposals;
create trigger set_updated_at
  before update on public.product_proposals
  for each row execute function public.set_updated_at();

alter table public.product_proposals enable row level security;

drop policy if exists product_proposals_select on public.product_proposals;
create policy product_proposals_select on public.product_proposals
  for select using (
    buyer_user_id = auth.uid()
    or public.has_store_role(store_id)
    or public.is_platform_admin()
  );

revoke all on table public.product_proposals from anon, authenticated;
grant select on table public.product_proposals to authenticated;

-- ---------------------------------------------------------------------------
-- Detail for negotiation surfaces (marketplace and public storefront).
-- ---------------------------------------------------------------------------

create or replace function public.product_negotiation_detail(p_product_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'product_id', p.id,
    'store_id', s.id,
    'store_name', s.name,
    'store_slug', s.slug,
    'store_whatsapp', s.whatsapp,
    'city', s.city,
    'state', s.state,
    'title', p.name,
    'description', p.description,
    'category', p.category,
    'price_cents', p.price_cents,
    'condition', p.condition,
    'image_url', p.image_url,
    'image_urls', coalesce(p.image_urls, '[]'::jsonb),
    'brand', p.brand,
    'model', p.model,
    'storage', p.storage,
    'ram', p.ram,
    'battery_health', p.battery_health,
    'dual_sim', p.dual_sim,
    'negotiation_mode', p.negotiation_mode,
    'trade_min_cash_cents', p.trade_min_cash_cents,
    'trade_accept_same_category', p.trade_accept_same_category,
    'trade_accept_other_categories', p.trade_accept_other_categories,
    'trade_accepted_categories', coalesce(p.trade_accepted_categories, '[]'::jsonb),
    'trade_accept_custom_proposals', p.trade_accept_custom_proposals,
    'trade_notes', p.trade_notes,
    'is_mine', (auth.uid() is not null and public.has_store_role(p.store_id))
  )
  from public.products p
  join public.stores s on s.id = p.store_id
  where p.id = p_product_id
    and p.deleted_at is null
    and p.status = 'AVAILABLE'
    and s.deleted_at is null
    and (
      s.is_public
      or exists (
        select 1 from public.marketplace_listings l
        where l.product_id = p.id and l.status = 'PUBLISHED'
      )
      or (auth.uid() is not null and public.has_store_role(p.store_id))
    )
  limit 1;
$$;

-- ---------------------------------------------------------------------------
-- Create proposal.
-- ---------------------------------------------------------------------------

create or replace function public.submit_product_proposal(
  p_product_id uuid,
  p_offer_type text,
  p_offered_product_id uuid default null,
  p_offered_source text default null,
  p_offered_name text default '',
  p_offered_description text default '',
  p_offered_category text default '',
  p_offered_condition text default 'Usado',
  p_offered_estimated_cents integer default 0,
  p_offered_image_urls jsonb default '[]'::jsonb,
  p_cash_cents integer default 0,
  p_message text default ''
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_target public.products;
  v_store public.stores;
  v_offer text := upper(coalesce(p_offer_type, ''));
  v_source text := upper(coalesce(p_offered_source, ''));
  v_offered public.products;
  v_offered_name text := '';
  v_offered_description text := '';
  v_offered_category text := '';
  v_offered_condition text := 'Usado';
  v_estimated integer := 0;
  v_images jsonb := coalesce(p_offered_image_urls, '[]'::jsonb);
  v_cash integer := greatest(coalesce(p_cash_cents, 0), 0);
  v_buyer_name text := 'Usuário';
  v_buyer_phone text;
  v_buyer_email text;
  v_buyer_store_id uuid;
  v_buyer_store_name text := '';
  v_total integer := 0;
  v_same boolean := false;
  v_listed boolean := false;
  v_proposal public.product_proposals;
begin
  if v_user is null then
    raise exception 'not authenticated';
  end if;

  select p.* into v_target
  from public.products p
  where p.id = p_product_id and p.deleted_at is null;
  if not found then
    raise exception 'product not found';
  end if;

  select s.* into v_store
  from public.stores s
  where s.id = v_target.store_id and s.deleted_at is null;
  if not found then
    raise exception 'store not found';
  end if;

  if public.has_store_role(v_target.store_id) then
    raise exception 'cannot propose to your own product';
  end if;
  if v_target.status <> 'AVAILABLE' then
    raise exception 'product is not available';
  end if;
  if not v_store.is_public and not exists (
    select 1 from public.marketplace_listings l
    where l.product_id = v_target.id and l.status = 'PUBLISHED'
  ) then
    raise exception 'product is not available for proposals';
  end if;

  if v_offer not in ('CASH', 'TRADE', 'TRADE_PLUS_CASH') then
    raise exception 'invalid offer type';
  end if;
  if v_target.negotiation_mode = 'CASH_ONLY' and v_offer <> 'CASH' then
    raise exception 'this listing only accepts cash';
  end if;
  if v_target.negotiation_mode = 'TRADE_ONLY' and v_offer <> 'TRADE' then
    raise exception 'this listing only accepts trade';
  end if;
  if v_target.negotiation_mode = 'TRADE_PLUS_CASH' and v_offer <> 'TRADE_PLUS_CASH' then
    raise exception 'this listing requires trade plus cash';
  end if;

  if jsonb_typeof(v_images) <> 'array' then
    raise exception 'invalid images payload';
  end if;
  if jsonb_array_length(v_images) > 8 then
    raise exception 'too many images';
  end if;

  if v_offer in ('CASH', 'TRADE_PLUS_CASH') and v_cash <= 0 then
    raise exception 'cash amount must be positive';
  end if;
  if v_offer = 'TRADE' then
    v_cash := 0;
  end if;
  if v_target.trade_min_cash_cents > 0
     and v_offer <> 'TRADE'
     and v_cash < v_target.trade_min_cash_cents then
    raise exception 'minimum cash amount is %', v_target.trade_min_cash_cents;
  end if;

  if v_offer in ('TRADE', 'TRADE_PLUS_CASH') then
    if v_source not in ('HALMEX', 'EXTERNAL') then
      raise exception 'offered product source is required';
    end if;

    if v_source = 'HALMEX' then
      if p_offered_product_id is null then
        raise exception 'offered product is required';
      end if;
      select p.* into v_offered
      from public.products p
      where p.id = p_offered_product_id and p.deleted_at is null;
      if not found then
        raise exception 'offered product not found';
      end if;
      if not public.has_store_role(v_offered.store_id) then
        raise exception 'offered product must belong to your store';
      end if;

      v_offered_name := v_offered.name;
      v_offered_description := coalesce(nullif(trim(p_offered_description), ''), v_offered.description);
      v_offered_category := coalesce(nullif(trim(p_offered_category), ''), v_offered.category, '');
      v_offered_condition := coalesce(nullif(trim(p_offered_condition), ''), v_offered.condition, 'Usado');
      v_estimated := case when coalesce(p_offered_estimated_cents, 0) > 0
        then p_offered_estimated_cents else v_offered.price_cents end;
      if jsonb_array_length(v_images) = 0 then
        v_images := coalesce(v_offered.image_urls, '[]'::jsonb);
        if jsonb_array_length(v_images) = 0 and coalesce(v_offered.image_url, '') <> '' then
          v_images := jsonb_build_array(v_offered.image_url);
        end if;
      end if;
    else
      v_offered_name := trim(coalesce(p_offered_name, ''));
      if v_offered_name = '' then
        raise exception 'offered product name is required';
      end if;
      v_offered_description := coalesce(p_offered_description, '');
      v_offered_category := trim(coalesce(p_offered_category, ''));
      v_offered_condition := coalesce(nullif(trim(p_offered_condition), ''), 'Usado');
      v_estimated := greatest(coalesce(p_offered_estimated_cents, 0), 0);
      if v_estimated <= 0 then
        raise exception 'offered product estimated value is required';
      end if;
      if jsonb_array_length(v_images) < 1 then
        raise exception 'offered product requires at least one photo';
      end if;
    end if;

    if v_estimated <= 0 then
      raise exception 'offered product estimated value is required';
    end if;

    v_same := length(trim(coalesce(v_target.category, ''))) > 0
      and lower(trim(coalesce(v_offered_category, ''))) = lower(trim(v_target.category));
    v_listed := exists (
      select 1
      from jsonb_array_elements_text(coalesce(v_target.trade_accepted_categories, '[]'::jsonb)) c
      where lower(trim(c)) = lower(trim(coalesce(v_offered_category, '')))
    );
    if not (
      (v_same and v_target.trade_accept_same_category)
      or (not v_same and v_target.trade_accept_other_categories)
      or v_listed
    ) then
      raise exception 'offered product category is not accepted';
    end if;
  else
    v_source := null;
    p_offered_product_id := null;
    v_estimated := 0;
    v_images := '[]'::jsonb;
  end if;

  select coalesce(nullif(trim(pf.name), ''), 'Usuário'), pf.phone, pf.email
    into v_buyer_name, v_buyer_phone, v_buyer_email
  from public.profiles pf
  where pf.user_id = v_user;
  if not found then
    v_buyer_name := 'Usuário';
  end if;

  select s.id, s.name into v_buyer_store_id, v_buyer_store_name
  from public.store_members m
  join public.stores s on s.id = m.store_id
  where m.user_id = v_user and s.deleted_at is null
  order by m.created_at
  limit 1;

  v_total := v_estimated + case when v_offer in ('CASH', 'TRADE_PLUS_CASH') then v_cash else 0 end;

  insert into public.product_proposals (
    store_id, product_id, product_title, product_price_cents, product_image_url,
    buyer_user_id, buyer_name, buyer_phone, buyer_email,
    buyer_store_id, buyer_store_name,
    offer_type, offered_product_source, offered_product_id, offered_product_name,
    offered_product_description, offered_product_category, offered_product_condition,
    offered_product_estimated_cents, offered_product_image_urls,
    cash_cents, difference_cents, message
  ) values (
    v_target.store_id, v_target.id, v_target.name, v_target.price_cents,
    coalesce(nullif(v_target.image_url, ''), v_target.image_urls->>0),
    v_user, v_buyer_name, v_buyer_phone, v_buyer_email,
    v_buyer_store_id, coalesce(v_buyer_store_name, ''),
    v_offer, v_source, v_offered_product_id, v_offered_name,
    v_offered_description, nullif(v_offered_category, ''), v_offered_condition,
    v_estimated, v_images,
    v_cash, v_target.price_cents - v_total, left(coalesce(p_message, ''), 1000)
  ) returning * into v_proposal;

  insert into public.notifications (store_id, kind, title, body, action_url)
  values (
    v_target.store_id,
    'PROPOSAL',
    'Nova proposta recebida',
    v_buyer_name || ' enviou uma proposta para ' || v_target.name,
    '/propostas/' || v_proposal.id
  );

  return to_jsonb(v_proposal);
end;
$$;

-- ---------------------------------------------------------------------------
-- Respond / cancel proposal.
-- ---------------------------------------------------------------------------

create or replace function public.respond_product_proposal(
  p_proposal_id uuid,
  p_status text,
  p_message text default ''
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_proposal public.product_proposals;
  v_status text := upper(coalesce(p_status, ''));
  v_response text := left(coalesce(p_message, ''), 1000);
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;

  select * into v_proposal
  from public.product_proposals
  where id = p_proposal_id
  for update;
  if not found then
    raise exception 'proposal not found';
  end if;

  if not public.has_store_role(v_proposal.store_id, array['owner', 'manager', 'seller'])
     and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;
  if v_proposal.status <> 'PENDING' then
    raise exception 'proposal already answered';
  end if;
  if v_status not in ('ACCEPTED', 'REJECTED') then
    raise exception 'invalid status';
  end if;

  update public.product_proposals
  set status = v_status,
      response_message = v_response,
      responded_at = now(),
      updated_at = now()
  where id = v_proposal.id;

  if v_proposal.buyer_store_id is not null then
    insert into public.notifications (store_id, user_id, kind, title, body, action_url)
    values (
      v_proposal.buyer_store_id,
      v_proposal.buyer_user_id,
      'PROPOSAL',
      case when v_status = 'ACCEPTED' then 'Proposta aceita' else 'Proposta recusada' end,
      'Sua proposta para ' || v_proposal.product_title || ' foi '
        || case when v_status = 'ACCEPTED' then 'aceita pelo vendedor.' else 'recusada pelo vendedor.' end,
      '/propostas/' || v_proposal.id
    );
  end if;
end;
$$;

create or replace function public.cancel_product_proposal(p_proposal_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_proposal public.product_proposals;
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;

  select * into v_proposal
  from public.product_proposals
  where id = p_proposal_id
  for update;
  if not found then
    raise exception 'proposal not found';
  end if;
  if v_proposal.buyer_user_id <> auth.uid() then
    raise exception 'not allowed';
  end if;
  if v_proposal.status <> 'PENDING' then
    raise exception 'proposal already answered';
  end if;

  update public.product_proposals
  set status = 'CANCELED',
      responded_at = now(),
      updated_at = now()
  where id = v_proposal.id;

  insert into public.notifications (store_id, kind, title, body, action_url)
  values (
    v_proposal.store_id,
    'PROPOSAL',
    'Proposta cancelada',
    v_proposal.buyer_name || ' cancelou a proposta para ' || v_proposal.product_title,
    '/propostas/' || v_proposal.id
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Marketplace feed with negotiation fields.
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
    exists (
      select 1 from public.store_members m
      where m.store_id = l.store_id and m.user_id = auth.uid()
    ) as is_mine,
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

-- ---------------------------------------------------------------------------
-- Public storefront products with negotiation fields.
-- ---------------------------------------------------------------------------

create or replace function public.public_storefront_products(p_slug text)
returns setof jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'id', p.id,
    'store_id', p.store_id,
    'name', p.name,
    'description', p.description,
    'category', p.category,
    'image_url', p.image_url,
    'image_urls', p.image_urls,
    'condition', p.condition,
    'price_cents', p.price_cents,
    'stock_quantity', p.stock_quantity,
    'status', p.status,
    'brand', p.brand,
    'model', p.model,
    'storage', p.storage,
    'ram', p.ram,
    'battery_health', p.battery_health,
    'dual_sim', p.dual_sim,
    'location', p.location,
    'negotiation_mode', p.negotiation_mode,
    'trade_min_cash_cents', p.trade_min_cash_cents,
    'trade_accept_same_category', p.trade_accept_same_category,
    'trade_accept_other_categories', p.trade_accept_other_categories,
    'trade_accepted_categories', coalesce(p.trade_accepted_categories, '[]'::jsonb),
    'trade_accept_custom_proposals', p.trade_accept_custom_proposals,
    'trade_notes', p.trade_notes,
    'created_at', p.created_at
  )
  from public.products p
  join public.stores s on s.id = p.store_id
  where lower(s.slug) = lower(trim(p_slug))
    and s.is_public
    and s.deleted_at is null
    and p.deleted_at is null
    and p.status = 'AVAILABLE'
  order by p.created_at desc;
$$;

-- ---------------------------------------------------------------------------
-- Grants.
-- ---------------------------------------------------------------------------

revoke all on function public.product_negotiation_detail(uuid) from public;
grant execute on function public.product_negotiation_detail(uuid) to anon, authenticated;

revoke all on function public.submit_product_proposal(
  uuid, text, uuid, text, text, text, text, text, integer, jsonb, integer, text
) from public;
grant execute on function public.submit_product_proposal(
  uuid, text, uuid, text, text, text, text, text, integer, jsonb, integer, text
) to authenticated;

revoke all on function public.respond_product_proposal(uuid, text, text) from public;
grant execute on function public.respond_product_proposal(uuid, text, text) to authenticated;

revoke all on function public.cancel_product_proposal(uuid) from public;
grant execute on function public.cancel_product_proposal(uuid) to authenticated;

revoke all on function public.marketplace_feed(integer, integer) from public;
revoke all on function public.marketplace_feed(integer, integer) from anon;
grant execute on function public.marketplace_feed(integer, integer) to authenticated;

revoke all on function public.public_storefront_products(text) from public;
grant execute on function public.public_storefront_products(text) to anon, authenticated;
