-- Marketplace real: terms acceptance, feed across stores and publishing.

create table if not exists public.marketplace_terms_acceptances (
  user_id uuid primary key references auth.users(id) on delete cascade,
  version text not null default 'v1',
  accepted_at timestamptz not null default now()
);

alter table public.marketplace_terms_acceptances enable row level security;

drop policy if exists marketplace_terms_own on public.marketplace_terms_acceptances;
create policy marketplace_terms_own on public.marketplace_terms_acceptances
  for all using (user_id = auth.uid()) with check (user_id = auth.uid());

create unique index if not exists ux_marketplace_listings_store_product
  on public.marketplace_listings (store_id, product_id)
  where product_id is not null;

drop policy if exists marketplace_listings_write on public.marketplace_listings;
create policy marketplace_listings_write on public.marketplace_listings
  for all using (
    public.has_store_role(store_id, array['owner','manager','seller'])
    or public.is_platform_admin()
  ) with check (
    public.has_store_role(store_id, array['owner','manager','seller'])
    or public.is_platform_admin()
  );

create or replace function public.marketplace_has_terms()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.marketplace_terms_acceptances
    where user_id = auth.uid()
  );
$$;

create or replace function public.accept_marketplace_terms()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then raise exception 'not authenticated'; end if;
  insert into public.marketplace_terms_acceptances (user_id, version)
  values (auth.uid(), 'v1')
  on conflict (user_id) do update
    set version = excluded.version, accepted_at = now();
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
  if not public.has_store_role(v_product.store_id, array['owner','manager','seller']) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;
  if not public.marketplace_has_terms() then
    raise exception 'marketplace terms not accepted';
  end if;

  select coalesce((pl.limits->>'listings')::integer, 0) into v_limit
  from public.subscriptions s
  join public.plans pl on pl.id = s.plan_id
  where s.store_id = v_product.store_id and s.status in ('active', 'trialing', 'past_due')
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
    v_product.store_id, p_product_id, 'BRIQUEPRO', v_product.name,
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
  if not public.has_store_role(v_store, array['owner','manager','seller']) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;

  update public.marketplace_listings
  set status = 'PAUSED', updated_at = now()
  where id = p_listing_id;
end;
$$;
