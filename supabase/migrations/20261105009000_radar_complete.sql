-- Radar completo: oportunidades por busca, upsert idempotente e índices de consulta.
alter table public.opportunities
  drop constraint if exists opportunities_store_id_source_external_id_key;

alter table public.opportunities
  add constraint opportunities_search_store_source_external_key
  unique (search_id, store_id, source, external_id);

create index if not exists opportunities_store_found_idx
  on public.opportunities (store_id, found_at desc);
create index if not exists opportunities_store_status_idx
  on public.opportunities (store_id, status);

create or replace function public.radar_upsert_opportunities(
  p_store_id uuid,
  p_search_id uuid,
  p_rows jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_total integer;
  v_existing integer;
begin
  if p_store_id is null or p_search_id is null then
    raise exception 'store e busca sao obrigatorios';
  end if;
  if not exists (
    select 1 from public.radar_searches
    where id = p_search_id and store_id = p_store_id
  ) then
    raise exception 'busca nao pertence a loja';
  end if;

  select coalesce(jsonb_array_length(p_rows), 0) into v_total;

  select count(*) into v_existing
  from jsonb_to_recordset(coalesce(p_rows, '[]'::jsonb)) as x(source text, external_id text)
  join public.opportunities o
    on o.store_id = p_store_id
   and o.search_id = p_search_id
   and o.source = x.source
   and o.external_id = x.external_id;

  insert into public.opportunities (
    search_id, store_id, source, external_id, title, description,
    price_cents, average_price_cents, location, url, image_url, found_at, status
  )
  select
    p_search_id, p_store_id, x.source, x.external_id, x.title,
    coalesce(x.description, ''), greatest(coalesce(x.price_cents, 0), 0),
    greatest(coalesce(x.average_price_cents, 0), 0), coalesce(x.location, ''),
    coalesce(x.url, ''), x.image_url, coalesce(x.found_at, now()), 'NEW'
  from jsonb_to_recordset(coalesce(p_rows, '[]'::jsonb)) as x(
    source text,
    external_id text,
    title text,
    description text,
    price_cents integer,
    average_price_cents integer,
    location text,
    url text,
    image_url text,
    found_at timestamptz
  )
  on conflict (search_id, store_id, source, external_id) do update set
    title = excluded.title,
    description = excluded.description,
    price_cents = excluded.price_cents,
    average_price_cents = excluded.average_price_cents,
    location = excluded.location,
    url = excluded.url,
    image_url = excluded.image_url;

  return jsonb_build_object(
    'inserted', greatest(v_total - v_existing, 0),
    'updated', v_existing
  );
end;
$$;

revoke all on function public.radar_upsert_opportunities(uuid, uuid, jsonb) from public;
revoke all on function public.radar_upsert_opportunities(uuid, uuid, jsonb) from anon;
revoke all on function public.radar_upsert_opportunities(uuid, uuid, jsonb) from authenticated;
grant execute on function public.radar_upsert_opportunities(uuid, uuid, jsonb) to service_role;
