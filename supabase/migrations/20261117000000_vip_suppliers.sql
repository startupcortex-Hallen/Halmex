-- Fornecedores VIP: diretório dinâmico gerenciado pelo painel admin.

create table if not exists public.vip_suppliers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null default '',
  tags text not null default '',
  city text,
  state text,
  whatsapp text,
  link_url text,
  photo_url text,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_vip_suppliers_order
  on public.vip_suppliers (is_active, sort_order, name);

create table if not exists public.vip_supplier_settings (
  id boolean primary key default true,
  title text not null default 'Fornecedores VIP',
  subtitle text not null default 'Contatos selecionados para o mercado de iPhones',
  group_title text not null default 'Grupo VIP de iPhones',
  group_description text not null default '',
  group_url text,
  group_photo_url text,
  disclaimer text not null default '',
  updated_at timestamptz not null default now(),
  constraint vip_supplier_settings_singleton check (id)
);

insert into public.vip_supplier_settings (id)
values (true)
on conflict (id) do nothing;

drop trigger if exists set_updated_at on public.vip_suppliers;
create trigger set_updated_at
  before update on public.vip_suppliers
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.vip_supplier_settings;
create trigger set_updated_at
  before update on public.vip_supplier_settings
  for each row execute function public.set_updated_at();

alter table public.vip_suppliers enable row level security;
alter table public.vip_supplier_settings enable row level security;

drop policy if exists vip_suppliers_read on public.vip_suppliers;
create policy vip_suppliers_read on public.vip_suppliers
  for select using (
    auth.role() = 'authenticated'
    and (is_active or public.is_platform_admin())
  );

drop policy if exists vip_suppliers_write on public.vip_suppliers;
create policy vip_suppliers_write on public.vip_suppliers
  for all using (public.is_platform_admin())
  with check (public.is_platform_admin());

drop policy if exists vip_supplier_settings_read on public.vip_supplier_settings;
create policy vip_supplier_settings_read on public.vip_supplier_settings
  for select using (auth.role() = 'authenticated');

drop policy if exists vip_supplier_settings_write on public.vip_supplier_settings;
create policy vip_supplier_settings_write on public.vip_supplier_settings
  for all using (public.is_platform_admin())
  with check (public.is_platform_admin());

-- Fotos dos fornecedores
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'supplier-assets',
  'supplier-assets',
  true,
  5242880,
  array['image/png', 'image/jpeg', 'image/webp', 'image/gif']
)
on conflict (id) do update set
  public = true,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists supplier_assets_public_read on storage.objects;
create policy supplier_assets_public_read on storage.objects
  for select using (bucket_id = 'supplier-assets');

drop policy if exists supplier_assets_insert on storage.objects;
create policy supplier_assets_insert on storage.objects
  for insert with check (
    bucket_id = 'supplier-assets' and public.is_platform_admin()
  );

drop policy if exists supplier_assets_update on storage.objects;
create policy supplier_assets_update on storage.objects
  for update using (
    bucket_id = 'supplier-assets' and public.is_platform_admin()
  ) with check (
    bucket_id = 'supplier-assets' and public.is_platform_admin()
  );

drop policy if exists supplier_assets_delete on storage.objects;
create policy supplier_assets_delete on storage.objects
  for delete using (
    bucket_id = 'supplier-assets' and public.is_platform_admin()
  );

-- Conteúdo inicial de exemplo. Contatos e convites reais da lista VIP são
-- cadastrados pelo painel administrativo e nunca devem ser versionados.
insert into public.vip_suppliers
  (id, name, description, tags, state, whatsapp, sort_order, is_active)
values
  ('a1000000-0000-4000-8000-000000000001', 'Fornecedor Exemplo 1',
   'Substitua este contato pelo fornecedor real no painel administrativo.', 'Exemplo', 'SP', '5511999999999', 1, false),
  ('a1000000-0000-4000-8000-000000000002', 'Fornecedor Exemplo 2',
   'Substitua este contato pelo fornecedor real no painel administrativo.', 'Exemplo', 'RJ', '5511999999998', 2, false),
  ('a1000000-0000-4000-8000-000000000003', 'Fornecedor Exemplo 3',
   'Substitua este contato pelo fornecedor real no painel administrativo.', 'Exemplo', 'MG', '5511999999997', 3, false)
on conflict (id) do nothing;

update public.vip_supplier_settings
set
  group_title = 'Grupo VIP de iPhones',
  group_description = 'Acesso ao grupo com ofertas e contatos selecionados. O convite pode ser alterado ou desativado pelos administradores.',
  disclaimer = 'A HALMEX reúne e organiza os contatos, mas não participa das negociações. Verifique CNPJ, reputação, nota fiscal e IMEI antes de fechar qualquer compra.'
where id = true
  and disclaimer = '';
