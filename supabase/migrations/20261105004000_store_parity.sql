-- Storefront parity: gallery, address, theme and product sync.

alter table public.stores
  add column if not exists store_title text not null default '',
  add column if not exists bio text not null default '',
  add column if not exists zip_code text,
  add column if not exists street text,
  add column if not exists address_number text,
  add column if not exists address_complement text,
  add column if not exists neighborhood text,
  add column if not exists storefront_theme text not null default 'dark',
  add column if not exists cta_color_preset text not null default 'briquepro',
  add column if not exists sync_products boolean not null default true;

create table if not exists public.store_photos (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  url text not null,
  storage_path text,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

alter table public.store_photos enable row level security;

drop policy if exists store_photos_public_read on public.store_photos;
create policy store_photos_public_read on public.store_photos
  for select using (
    exists (
      select 1 from public.stores s
      where s.id = store_photos.store_id
        and s.is_public
        and s.deleted_at is null
    )
  );

drop policy if exists store_photos_member_read on public.store_photos;
create policy store_photos_member_read on public.store_photos
  for select using (public.has_store_role(store_id) or public.is_platform_admin());

drop policy if exists store_photos_write on public.store_photos;
create policy store_photos_write on public.store_photos
  for all using (
    public.has_store_role(store_id, array['owner','manager'])
    or public.is_platform_admin()
  ) with check (
    public.has_store_role(store_id, array['owner','manager'])
    or public.is_platform_admin()
  );
