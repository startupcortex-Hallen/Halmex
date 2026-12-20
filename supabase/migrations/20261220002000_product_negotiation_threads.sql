-- Sistema de negociação HALMEX — parte 2:
-- threads de negociação, contrapropostas (vendedor <-> comprador) e histórico.
--
-- Corrige ainda o bug da migration anterior em que a regra de "torna" minima
-- comparava v_offer <> 'TRADE_ONLY' (sempre verdadeiro) em vez de 'TRADE', o
-- que rejeitava propostas SOMENTE TROCA quando o anuncio tinha valor minimo.
--
-- Todas as escritas continuam exclusivamente via RPCs SECURITY DEFINER.

-- ---------------------------------------------------------------------------
-- 1) Colunas de thread / contraproposta
-- ---------------------------------------------------------------------------

alter table public.product_proposals
  add column if not exists thread_id uuid,
  add column if not exists parent_proposal_id uuid references public.product_proposals(id) on delete set null,
  add column if not exists sender_role text not null default 'BUYER',
  add column if not exists offer_round integer not null default 1;

update public.product_proposals
set thread_id = id
where thread_id is null;

update public.product_proposals
set offer_round = 1
where offer_round < 1;

alter table public.product_proposals
  alter column thread_id set not null;

alter table public.product_proposals
  drop constraint if exists product_proposals_status_check;
alter table public.product_proposals
  add constraint product_proposals_status_check
  check (status in ('PENDING', 'ACCEPTED', 'REJECTED', 'CANCELED', 'COUNTERED'));

alter table public.product_proposals
  drop constraint if exists product_proposals_sender_role_check;
alter table public.product_proposals
  add constraint product_proposals_sender_role_check
  check (sender_role in ('BUYER', 'SELLER'));

alter table public.product_proposals
  drop constraint if exists product_proposals_offer_round_check;
alter table public.product_proposals
  add constraint product_proposals_offer_round_check
  check (offer_round >= 1);

create index if not exists idx_product_proposals_thread
  on public.product_proposals(thread_id, offer_round);
create index if not exists idx_product_proposals_parent
  on public.product_proposals(parent_proposal_id);
create index if not exists idx_product_proposals_pending
  on public.product_proposals(product_id, buyer_user_id)
  where status = 'PENDING';

-- ---------------------------------------------------------------------------
-- 2) Historico de eventos da negociacao
-- ---------------------------------------------------------------------------

create table if not exists public.product_proposal_events (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.product_proposals(id) on delete cascade,
  proposal_id uuid references public.product_proposals(id) on delete set null,
  store_id uuid not null references public.stores(id) on delete cascade,
  buyer_user_id uuid not null references auth.users(id) on delete cascade,
  actor_user_id uuid references auth.users(id) on delete set null,
  actor_role text not null default 'SYSTEM'
    check (actor_role in ('BUYER', 'SELLER', 'SYSTEM')),
  event_type text not null
    check (event_type in ('CREATED', 'COUNTERED', 'ACCEPTED', 'REJECTED', 'CANCELED')),
  message text not null default '',
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_product_proposal_events_thread
  on public.product_proposal_events(thread_id, created_at);
create index if not exists idx_product_proposal_events_store
  on public.product_proposal_events(store_id);

alter table public.product_proposal_events enable row level security;

drop policy if exists product_proposal_events_select on public.product_proposal_events;
create policy product_proposal_events_select on public.product_proposal_events
  for select using (
    buyer_user_id = auth.uid()
    or public.has_store_role(store_id)
    or public.is_platform_admin()
  );

revoke all on table public.product_proposal_events from public;
revoke all on table public.product_proposal_events from anon;
revoke all on table public.product_proposal_events from authenticated;
grant select on table public.product_proposal_events to authenticated;

-- Backfill idempotente do historico para propostas criadas antes desta migration.
insert into public.product_proposal_events (
  thread_id, proposal_id, store_id, buyer_user_id, actor_user_id, actor_role,
  event_type, message, metadata, created_at
)
select
  p.thread_id, p.id, p.store_id, p.buyer_user_id, p.buyer_user_id, 'BUYER',
  'CREATED', p.message,
  jsonb_build_object(
    'offer_type', p.offer_type,
    'cash_cents', p.cash_cents,
    'offered_product_estimated_cents', p.offered_product_estimated_cents
  ),
  p.created_at
from public.product_proposals p
where not exists (
  select 1 from public.product_proposal_events e
  where e.proposal_id = p.id and e.event_type = 'CREATED'
);

insert into public.product_proposal_events (
  thread_id, proposal_id, store_id, buyer_user_id, actor_user_id, actor_role,
  event_type, message, metadata, created_at
)
select
  p.thread_id, p.id, p.store_id, p.buyer_user_id,
  case when p.status = 'CANCELED' then p.buyer_user_id else null end,
  case when p.status = 'CANCELED' then 'BUYER' else 'SELLER' end,
  p.status, p.response_message,
  jsonb_build_object('offer_type', p.offer_type, 'backfilled', true),
  coalesce(p.responded_at, p.updated_at)
from public.product_proposals p
where p.status in ('ACCEPTED', 'REJECTED', 'CANCELED')
  and not exists (
    select 1 from public.product_proposal_events e
    where e.proposal_id = p.id and e.event_type = p.status
  );

-- ---------------------------------------------------------------------------
-- 3) Validacao compartilhada da oferta (submit e contraproposta)
-- ---------------------------------------------------------------------------

create or replace function public.validate_product_proposal_offer(
  p_target public.products,
  p_offer_type text,
  p_offered_product_id uuid,
  p_offered_source text,
  p_offered_name text,
  p_offered_description text,
  p_offered_category text,
  p_offered_condition text,
  p_offered_estimated_cents integer,
  p_offered_image_urls jsonb,
  p_cash_cents integer,
  p_require_images boolean default true
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_offer text := upper(coalesce(p_offer_type, ''));
  v_source text := upper(coalesce(p_offered_source, ''));
  v_offered public.products;
  v_name text := '';
  v_description text := '';
  v_category text := '';
  v_condition text := 'Usado';
  v_estimated integer := 0;
  v_images jsonb := coalesce(p_offered_image_urls, '[]'::jsonb);
  v_cash integer := greatest(coalesce(p_cash_cents, 0), 0);
  v_same boolean := false;
  v_listed boolean := false;
  v_total integer := 0;
begin
  if p_target.id is null then
    raise exception 'product not found';
  end if;

  if v_offer not in ('CASH', 'TRADE', 'TRADE_PLUS_CASH') then
    raise exception 'invalid offer type';
  end if;

  if p_target.negotiation_mode = 'CASH_ONLY' and v_offer <> 'CASH' then
    raise exception 'this listing only accepts cash';
  end if;
  if p_target.negotiation_mode = 'TRADE_ONLY' and v_offer <> 'TRADE' then
    raise exception 'this listing only accepts trade';
  end if;
  if p_target.negotiation_mode = 'TRADE_PLUS_CASH' and v_offer <> 'TRADE_PLUS_CASH' then
    raise exception 'this listing requires trade plus cash';
  end if;

  if jsonb_typeof(v_images) <> 'array' then
    raise exception 'invalid images payload';
  end if;
  if jsonb_array_length(v_images) > 8 then
    raise exception 'too many images';
  end if;
  if exists (
    select 1
    from jsonb_array_elements_text(v_images) img
    where length(trim(img)) = 0 or length(img) > 500
  ) then
    raise exception 'invalid image url';
  end if;

  if v_offer in ('CASH', 'TRADE_PLUS_CASH') and v_cash <= 0 then
    raise exception 'cash amount must be positive';
  end if;
  if v_offer = 'TRADE' then
    v_cash := 0;
  end if;

  -- O valor minimo em dinheiro so se aplica a ofertas que incluem dinheiro.
  -- Propostas SOMENTE TROCA (TRADE) nunca exigem torna.
  if p_target.trade_min_cash_cents > 0
     and v_offer <> 'TRADE'
     and v_cash < p_target.trade_min_cash_cents then
    raise exception 'minimum cash amount is %', p_target.trade_min_cash_cents;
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
      if v_offered.id = p_target.id then
        raise exception 'offered product must be different from the target product';
      end if;
      if v_offered.status <> 'AVAILABLE' or v_offered.stock_quantity <= 0 then
        raise exception 'offered product is not available';
      end if;

      v_name := left(v_offered.name, 160);
      v_description := left(
        coalesce(nullif(trim(p_offered_description), ''), v_offered.description, ''),
        2000
      );
      v_category := left(
        coalesce(nullif(trim(p_offered_category), ''), v_offered.category, ''),
        80
      );
      v_condition := left(
        coalesce(nullif(trim(p_offered_condition), ''), v_offered.condition, 'Usado'),
        40
      );
      v_estimated := case
        when coalesce(p_offered_estimated_cents, 0) > 0 then p_offered_estimated_cents
        else v_offered.price_cents
      end;
      if jsonb_array_length(v_images) = 0 then
        v_images := coalesce(v_offered.image_urls, '[]'::jsonb);
        if jsonb_array_length(v_images) = 0 and coalesce(v_offered.image_url, '') <> '' then
          v_images := jsonb_build_array(v_offered.image_url);
        end if;
      end if;
    else
      p_offered_product_id := null;
      v_name := left(trim(coalesce(p_offered_name, '')), 160);
      if v_name = '' then
        raise exception 'offered product name is required';
      end if;
      v_description := left(coalesce(p_offered_description, ''), 2000);
      v_category := left(trim(coalesce(p_offered_category, '')), 80);
      v_condition := left(coalesce(nullif(trim(p_offered_condition), ''), 'Usado'), 40);
      v_estimated := greatest(coalesce(p_offered_estimated_cents, 0), 0);
      if v_estimated <= 0 then
        raise exception 'offered product estimated value is required';
      end if;
      if p_require_images and jsonb_array_length(v_images) < 1 then
        raise exception 'offered product requires at least one photo';
      end if;
    end if;

    if v_estimated <= 0 then
      raise exception 'offered product estimated value is required';
    end if;

    v_same := length(trim(coalesce(p_target.category, ''))) > 0
      and lower(trim(coalesce(v_category, ''))) = lower(trim(p_target.category));
    v_listed := exists (
      select 1
      from jsonb_array_elements_text(coalesce(p_target.trade_accepted_categories, '[]'::jsonb)) c
      where lower(trim(c)) = lower(trim(coalesce(v_category, '')))
    );
    if not (
      (v_same and p_target.trade_accept_same_category)
      or (not v_same and p_target.trade_accept_other_categories)
      or v_listed
    ) then
      raise exception 'offered product category is not accepted';
    end if;
  else
    v_source := '';
    p_offered_product_id := null;
    v_estimated := 0;
    v_images := '[]'::jsonb;
  end if;

  v_total := v_estimated + case when v_offer in ('CASH', 'TRADE_PLUS_CASH') then v_cash else 0 end;

  return jsonb_build_object(
    'offer_type', v_offer,
    'offered_product_source', nullif(v_source, ''),
    'offered_product_id', p_offered_product_id,
    'offered_product_name', v_name,
    'offered_product_description', v_description,
    'offered_product_category', nullif(v_category, ''),
    'offered_product_condition', v_condition,
    'offered_product_estimated_cents', v_estimated,
    'offered_product_image_urls', v_images,
    'cash_cents', v_cash,
    'total_cents', v_total
  );
end;
$$;

revoke all on function public.validate_product_proposal_offer(
  public.products, text, uuid, text, text, text, text, text, integer, jsonb, integer, boolean
) from public;
revoke all on function public.validate_product_proposal_offer(
  public.products, text, uuid, text, text, text, text, text, integer, jsonb, integer, boolean
) from anon;
revoke all on function public.validate_product_proposal_offer(
  public.products, text, uuid, text, text, text, text, text, integer, jsonb, integer, boolean
) from authenticated;

-- ---------------------------------------------------------------------------
-- 4) Enviar proposta (comprador) — corrigida e com thread/evento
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
  v_offer jsonb;
  v_proposal public.product_proposals;
  v_buyer_name text := 'Usuário';
  v_buyer_phone text;
  v_buyer_email text;
  v_buyer_store_id uuid;
  v_buyer_store_name text := '';
  v_message text := left(coalesce(p_message, ''), 1000);
  v_id uuid := gen_random_uuid();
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

  if exists (
    select 1 from public.product_proposals pp
    where pp.product_id = v_target.id
      and pp.buyer_user_id = v_user
      and pp.status = 'PENDING'
  ) then
    raise exception 'pending_proposal_exists' using errcode = 'P0001';
  end if;

  v_offer := public.validate_product_proposal_offer(
    v_target, p_offer_type, p_offered_product_id, p_offered_source,
    p_offered_name, p_offered_description, p_offered_category, p_offered_condition,
    p_offered_estimated_cents, p_offered_image_urls, p_cash_cents, true
  );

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
  if v_buyer_store_id is null then
    select s.id, s.name into v_buyer_store_id, v_buyer_store_name
    from public.stores s
    where s.owner_id = v_user and s.deleted_at is null
    order by s.created_at
    limit 1;
  end if;

  insert into public.product_proposals (
    id, thread_id, store_id, product_id, product_title, product_price_cents, product_image_url,
    buyer_user_id, buyer_name, buyer_phone, buyer_email,
    buyer_store_id, buyer_store_name,
    offer_type, offered_product_source, offered_product_id, offered_product_name,
    offered_product_description, offered_product_category, offered_product_condition,
    offered_product_estimated_cents, offered_product_image_urls,
    cash_cents, difference_cents, message, status, sender_role, offer_round
  ) values (
    v_id, v_id, v_target.store_id, v_target.id, v_target.name, v_target.price_cents,
    coalesce(nullif(v_target.image_url, ''), v_target.image_urls->>0),
    v_user, v_buyer_name, v_buyer_phone, v_buyer_email,
    v_buyer_store_id, coalesce(v_buyer_store_name, ''),
    v_offer->>'offer_type',
    nullif(v_offer->>'offered_product_source', ''),
    nullif(v_offer->>'offered_product_id', '')::uuid,
    v_offer->>'offered_product_name',
    v_offer->>'offered_product_description',
    nullif(v_offer->>'offered_product_category', ''),
    v_offer->>'offered_product_condition',
    (v_offer->>'offered_product_estimated_cents')::integer,
    coalesce(v_offer->'offered_product_image_urls', '[]'::jsonb),
    (v_offer->>'cash_cents')::integer,
    v_target.price_cents - (v_offer->>'total_cents')::integer,
    v_message,
    'PENDING',
    'BUYER',
    1
  ) returning * into v_proposal;

  insert into public.product_proposal_events (
    thread_id, proposal_id, store_id, buyer_user_id, actor_user_id,
    actor_role, event_type, message, metadata
  ) values (
    v_proposal.thread_id, v_proposal.id, v_proposal.store_id, v_proposal.buyer_user_id,
    v_user, 'BUYER', 'CREATED', v_message,
    jsonb_build_object(
      'offer_type', v_proposal.offer_type,
      'cash_cents', v_proposal.cash_cents,
      'offered_product_estimated_cents', v_proposal.offered_product_estimated_cents
    )
  );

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
-- 5) Responder proposta (aceitar / recusar) — somente o destinatario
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
  v_acting_as_seller boolean := false;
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
  if v_proposal.status <> 'PENDING' then
    raise exception 'proposal already answered';
  end if;
  if v_status not in ('ACCEPTED', 'REJECTED') then
    raise exception 'invalid status';
  end if;

  if v_proposal.sender_role = 'BUYER' then
    if not (public.has_store_role(v_proposal.store_id, array['owner', 'manager', 'seller'])
        or public.is_platform_admin()) then
      raise exception 'not allowed';
    end if;
    v_acting_as_seller := true;
  else
    if v_proposal.buyer_user_id <> auth.uid() then
      raise exception 'not allowed';
    end if;
    v_acting_as_seller := false;
  end if;

  update public.product_proposals
  set status = v_status,
      response_message = v_response,
      responded_at = now(),
      updated_at = now()
  where id = v_proposal.id;

  insert into public.product_proposal_events (
    thread_id, proposal_id, store_id, buyer_user_id, actor_user_id,
    actor_role, event_type, message, metadata
  ) values (
    v_proposal.thread_id, v_proposal.id, v_proposal.store_id, v_proposal.buyer_user_id,
    auth.uid(),
    case when v_acting_as_seller then 'SELLER' else 'BUYER' end,
    v_status,
    v_response,
    jsonb_build_object(
      'offer_type', v_proposal.offer_type,
      'cash_cents', v_proposal.cash_cents,
      'offered_product_estimated_cents', v_proposal.offered_product_estimated_cents,
      'offer_round', v_proposal.offer_round
    )
  );

  if v_acting_as_seller then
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
  else
    insert into public.notifications (store_id, kind, title, body, action_url)
    values (
      v_proposal.store_id,
      'PROPOSAL',
      case when v_status = 'ACCEPTED' then 'Contraproposta aceita' else 'Contraproposta recusada' end,
      coalesce(nullif(v_proposal.buyer_name, ''), 'O comprador') || ' '
        || case when v_status = 'ACCEPTED' then 'aceitou' else 'recusou' end
        || ' sua contraproposta para ' || v_proposal.product_title || '.',
      '/propostas/' || v_proposal.id
    );
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- 6) Contraproposta — o destinatario responde com novas condicoes
-- ---------------------------------------------------------------------------

create or replace function public.counter_product_proposal(
  p_proposal_id uuid,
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
  v_proposal public.product_proposals;
  v_target public.products;
  v_offer jsonb;
  v_new public.product_proposals;
  v_new_id uuid := gen_random_uuid();
  v_message text := left(coalesce(p_message, ''), 1000);
  v_new_role text;
  v_offer_type text := upper(coalesce(p_offer_type, ''));
  v_source text := upper(coalesce(p_offered_source, ''));
  v_require_images boolean := true;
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
  if v_proposal.status <> 'PENDING' then
    raise exception 'proposal already answered';
  end if;

  if v_proposal.sender_role = 'BUYER' then
    if not (public.has_store_role(v_proposal.store_id, array['owner', 'manager', 'seller'])
        or public.is_platform_admin()) then
      raise exception 'not allowed';
    end if;
    v_new_role := 'SELLER';
  else
    if v_proposal.buyer_user_id <> auth.uid() then
      raise exception 'not allowed';
    end if;
    v_new_role := 'BUYER';
  end if;

  if v_proposal.product_id is null then
    raise exception 'product not found';
  end if;
  select p.* into v_target
  from public.products p
  where p.id = v_proposal.product_id and p.deleted_at is null;
  if not found then
    raise exception 'product not found';
  end if;
  if v_target.status <> 'AVAILABLE' then
    raise exception 'product is not available';
  end if;

  -- Na contraproposta do vendedor o produto descrito e o que o comprador deve
  -- entregar; ele nao pode escolher um produto do proprio estoque como oferta.
  if v_new_role = 'SELLER' and v_offer_type in ('TRADE', 'TRADE_PLUS_CASH') then
    if v_source = 'HALMEX' then
      raise exception 'seller counter must describe the expected product';
    end if;
    p_offered_source := 'EXTERNAL';
    v_source := 'EXTERNAL';
    v_require_images := false;
  end if;

  v_offer := public.validate_product_proposal_offer(
    v_target, v_offer_type, p_offered_product_id, p_offered_source,
    p_offered_name, p_offered_description, p_offered_category, p_offered_condition,
    p_offered_estimated_cents, p_offered_image_urls, p_cash_cents, v_require_images
  );

  insert into public.product_proposals (
    id, thread_id, parent_proposal_id, store_id, product_id, product_title,
    product_price_cents, product_image_url, buyer_user_id, buyer_name,
    buyer_phone, buyer_email, buyer_store_id, buyer_store_name,
    offer_type, offered_product_source, offered_product_id, offered_product_name,
    offered_product_description, offered_product_category, offered_product_condition,
    offered_product_estimated_cents, offered_product_image_urls,
    cash_cents, difference_cents, message, status, sender_role, offer_round
  ) values (
    v_new_id,
    v_proposal.thread_id,
    v_proposal.id,
    v_proposal.store_id,
    v_proposal.product_id,
    v_target.name,
    v_target.price_cents,
    coalesce(nullif(v_target.image_url, ''), v_target.image_urls->>0),
    v_proposal.buyer_user_id,
    v_proposal.buyer_name,
    v_proposal.buyer_phone,
    v_proposal.buyer_email,
    v_proposal.buyer_store_id,
    v_proposal.buyer_store_name,
    v_offer->>'offer_type',
    nullif(v_offer->>'offered_product_source', ''),
    nullif(v_offer->>'offered_product_id', '')::uuid,
    v_offer->>'offered_product_name',
    v_offer->>'offered_product_description',
    nullif(v_offer->>'offered_product_category', ''),
    v_offer->>'offered_product_condition',
    (v_offer->>'offered_product_estimated_cents')::integer,
    coalesce(v_offer->'offered_product_image_urls', '[]'::jsonb),
    (v_offer->>'cash_cents')::integer,
    v_target.price_cents - (v_offer->>'total_cents')::integer,
    v_message,
    'PENDING',
    v_new_role,
    v_proposal.offer_round + 1
  ) returning * into v_new;

  update public.product_proposals
  set status = 'COUNTERED',
      responded_at = now(),
      updated_at = now()
  where id = v_proposal.id;

  insert into public.product_proposal_events (
    thread_id, proposal_id, store_id, buyer_user_id, actor_user_id,
    actor_role, event_type, message, metadata
  ) values
    (
      v_proposal.thread_id, v_proposal.id, v_proposal.store_id, v_proposal.buyer_user_id,
      auth.uid(), v_new_role, 'COUNTERED', '',
      jsonb_build_object('counter_proposal_id', v_new.id, 'offer_round', v_new.offer_round)
    ),
    (
      v_new.thread_id, v_new.id, v_new.store_id, v_new.buyer_user_id,
      auth.uid(), v_new_role, 'CREATED', v_message,
      jsonb_build_object(
        'offer_type', v_new.offer_type,
        'cash_cents', v_new.cash_cents,
        'offered_product_estimated_cents', v_new.offered_product_estimated_cents,
        'offer_round', v_new.offer_round
      )
    );

  if v_new_role = 'SELLER' then
    if v_new.buyer_store_id is not null then
      insert into public.notifications (store_id, user_id, kind, title, body, action_url)
      values (
        v_new.buyer_store_id,
        v_new.buyer_user_id,
        'PROPOSAL',
        'Contraproposta recebida',
        v_target.name || ': o vendedor enviou uma contraproposta para sua proposta.',
        '/propostas/' || v_new.id
      );
    end if;
  else
    insert into public.notifications (store_id, kind, title, body, action_url)
    values (
      v_new.store_id,
      'PROPOSAL',
      'Contraproposta recebida',
      coalesce(nullif(v_new.buyer_name, ''), 'O comprador')
        || ' enviou uma contraproposta para ' || v_target.name || '.',
      '/propostas/' || v_new.id
    );
  end if;

  return to_jsonb(v_new);
end;
$$;

-- ---------------------------------------------------------------------------
-- 7) Cancelar proposta — somente quem enviou a oferta pendente
-- ---------------------------------------------------------------------------

create or replace function public.cancel_product_proposal(p_proposal_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_proposal public.product_proposals;
  v_by_buyer boolean := false;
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
  if v_proposal.status <> 'PENDING' then
    raise exception 'proposal already answered';
  end if;

  if v_proposal.sender_role = 'BUYER' then
    if v_proposal.buyer_user_id <> auth.uid() then
      raise exception 'not allowed';
    end if;
    v_by_buyer := true;
  else
    if not (public.has_store_role(v_proposal.store_id, array['owner', 'manager', 'seller'])
        or public.is_platform_admin()) then
      raise exception 'not allowed';
    end if;
    v_by_buyer := false;
  end if;

  update public.product_proposals
  set status = 'CANCELED',
      responded_at = now(),
      updated_at = now()
  where id = v_proposal.id;

  insert into public.product_proposal_events (
    thread_id, proposal_id, store_id, buyer_user_id, actor_user_id,
    actor_role, event_type, message, metadata
  ) values (
    v_proposal.thread_id, v_proposal.id, v_proposal.store_id, v_proposal.buyer_user_id,
    auth.uid(),
    case when v_by_buyer then 'BUYER' else 'SELLER' end,
    'CANCELED',
    '',
    jsonb_build_object('offer_round', v_proposal.offer_round)
  );

  if v_by_buyer then
    insert into public.notifications (store_id, kind, title, body, action_url)
    values (
      v_proposal.store_id,
      'PROPOSAL',
      'Proposta cancelada',
      v_proposal.buyer_name || ' cancelou a proposta para ' || v_proposal.product_title,
      '/propostas/' || v_proposal.id
    );
  elsif v_proposal.buyer_store_id is not null then
    insert into public.notifications (store_id, user_id, kind, title, body, action_url)
    values (
      v_proposal.buyer_store_id,
      v_proposal.buyer_user_id,
      'PROPOSAL',
      'Contraproposta cancelada',
      'O vendedor cancelou a contraproposta para ' || v_proposal.product_title || '.',
      '/propostas/' || v_proposal.id
    );
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- 8) Marketplace feed: is_mine via has_store_role (cobre owner e membros)
-- ---------------------------------------------------------------------------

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

-- ---------------------------------------------------------------------------
-- 9) Grants
-- ---------------------------------------------------------------------------

revoke all on function public.counter_product_proposal(
  uuid, text, uuid, text, text, text, text, text, integer, jsonb, integer, text
) from public;
revoke all on function public.counter_product_proposal(
  uuid, text, uuid, text, text, text, text, text, integer, jsonb, integer, text
) from anon;
grant execute on function public.counter_product_proposal(
  uuid, text, uuid, text, text, text, text, text, integer, jsonb, integer, text
) to authenticated;

revoke all on function public.submit_product_proposal(
  uuid, text, uuid, text, text, text, text, text, integer, jsonb, integer, text
) from anon;
grant execute on function public.submit_product_proposal(
  uuid, text, uuid, text, text, text, text, text, integer, jsonb, integer, text
) to authenticated;

revoke all on function public.respond_product_proposal(uuid, text, text) from anon;
grant execute on function public.respond_product_proposal(uuid, text, text) to authenticated;

revoke all on function public.cancel_product_proposal(uuid) from anon;
grant execute on function public.cancel_product_proposal(uuid) to authenticated;
