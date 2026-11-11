-- Public storefront must expose only the fields a customer needs.
-- The base tables keep member-only RLS; anonymous reads go through these
-- SECURITY DEFINER functions instead of selecting stores/products directly.

create or replace function public.store_is_public(p_store_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.stores s
    where s.id = p_store_id
      and s.is_public
      and s.deleted_at is null
  );
$$;

create or replace function public.public_storefront(p_slug text)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'id', s.id,
    'name', s.name,
    'slug', s.slug,
    'owner_name', s.owner_name,
    'logo_url', s.logo_url,
    'cover_url', s.cover_url,
    'description', s.description,
    'store_title', s.store_title,
    'bio', s.bio,
    'whatsapp', s.whatsapp,
    'phone', s.phone,
    'city', s.city,
    'state', s.state,
    'zip_code', s.zip_code,
    'street', s.street,
    'address_number', s.address_number,
    'address_complement', s.address_complement,
    'neighborhood', s.neighborhood,
    'primary_color', s.primary_color,
    'storefront_theme', s.storefront_theme,
    'cta_color_preset', s.cta_color_preset,
    'sync_products', s.sync_products
  )
  from public.stores s
  where lower(s.slug) = lower(trim(p_slug))
    and s.is_public
    and s.deleted_at is null
  limit 1;
$$;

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

revoke all on function public.store_is_public(uuid) from public;
revoke all on function public.public_storefront(text) from public;
revoke all on function public.public_storefront_products(text) from public;
grant execute on function public.store_is_public(uuid) to anon, authenticated;
grant execute on function public.public_storefront(text) to anon, authenticated;
grant execute on function public.public_storefront_products(text) to anon, authenticated;

-- Storefront photos may still be read by anonymous visitors, but only when
-- the owning store is public. The helper bypasses the new store RLS.
drop policy if exists store_photos_public_read on public.store_photos;
create policy store_photos_public_read on public.store_photos
  for select using (public.store_is_public(store_id));

-- Members keep full access to their own store and products.
drop policy if exists stores_select on public.stores;
create policy stores_select on public.stores for select using (
  owner_id = auth.uid()
  or exists (select 1 from public.store_members m where m.store_id = stores.id and m.user_id = auth.uid())
  or public.is_platform_admin()
);

drop policy if exists products_public_read on public.products;
