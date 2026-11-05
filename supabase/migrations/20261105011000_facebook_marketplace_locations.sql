-- Cache de localidades do Facebook Marketplace: cidade/UF -> ID de localização.
create table if not exists public.facebook_marketplace_locations (
  city_key text primary key,
  city text not null,
  state text not null default '',
  location_id text not null,
  resolved_at timestamptz not null default now()
);

alter table public.facebook_marketplace_locations enable row level security;

revoke all on table public.facebook_marketplace_locations from anon;
revoke all on table public.facebook_marketplace_locations from authenticated;
