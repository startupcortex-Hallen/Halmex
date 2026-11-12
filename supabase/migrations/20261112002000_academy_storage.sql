-- Academy: bucket privado para materiais complementares.
-- Vídeos grandes ficam exclusivamente no provedor de streaming; o bucket
-- aceita apenas materiais de apoio e tem limite de tamanho.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'academy-materials',
  'academy-materials',
  false,
  52428800,
  array[
    'application/pdf',
    'application/zip',
    'application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.ms-excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'image/png',
    'image/jpeg',
    'image/webp',
    'text/plain'
  ]
)
on conflict (id) do update set
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists academy_materials_storage_select on storage.objects;
create policy academy_materials_storage_select on storage.objects
  for select using (
    bucket_id = 'academy-materials'
    and auth.role() = 'authenticated'
    and (storage.foldername(name))[1] = 'course'
    and (storage.foldername(name))[2] ~ '^[0-9a-fA-F-]{36}$'
    and public.academy_manages_course(((storage.foldername(name))[2])::uuid)
  );

drop policy if exists academy_materials_storage_insert on storage.objects;
create policy academy_materials_storage_insert on storage.objects
  for insert with check (
    bucket_id = 'academy-materials'
    and auth.role() = 'authenticated'
    and (storage.foldername(name))[1] = 'course'
    and (storage.foldername(name))[2] ~ '^[0-9a-fA-F-]{36}$'
    and public.academy_manages_course(((storage.foldername(name))[2])::uuid)
  );

drop policy if exists academy_materials_storage_update on storage.objects;
create policy academy_materials_storage_update on storage.objects
  for update using (
    bucket_id = 'academy-materials'
    and auth.role() = 'authenticated'
    and (storage.foldername(name))[1] = 'course'
    and (storage.foldername(name))[2] ~ '^[0-9a-fA-F-]{36}$'
    and public.academy_manages_course(((storage.foldername(name))[2])::uuid)
  )
  with check (
    bucket_id = 'academy-materials'
    and auth.role() = 'authenticated'
    and (storage.foldername(name))[1] = 'course'
    and (storage.foldername(name))[2] ~ '^[0-9a-fA-F-]{36}$'
    and public.academy_manages_course(((storage.foldername(name))[2])::uuid)
  );

drop policy if exists academy_materials_storage_delete on storage.objects;
create policy academy_materials_storage_delete on storage.objects
  for delete using (
    bucket_id = 'academy-materials'
    and auth.role() = 'authenticated'
    and (storage.foldername(name))[1] = 'course'
    and (storage.foldername(name))[2] ~ '^[0-9a-fA-F-]{36}$'
    and public.academy_manages_course(((storage.foldername(name))[2])::uuid)
  );
