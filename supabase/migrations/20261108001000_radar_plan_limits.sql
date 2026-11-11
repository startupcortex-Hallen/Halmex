-- Enforce plan limits for Radar searches at the database layer.
-- The app may call the table directly, so this trigger protects both the
-- Flutter client and any future integration.

create or replace function public.enforce_radar_search_limits()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_limits jsonb;
  v_limit integer;
  v_frequency integer;
  v_count integer;
begin
  select p.limits into v_limits
  from public.subscriptions s
  join public.plans p on p.id = s.plan_id
  where s.store_id = new.store_id
    and s.status in ('active', 'trialing')
    and (s.current_period_end is null or s.current_period_end > now())
  order by s.created_at desc
  limit 1;

  v_limits := coalesce(v_limits, '{"searches":1,"frequency_minutes":60}'::jsonb);
  v_limit := coalesce((v_limits->>'searches')::integer, 1);
  v_frequency := coalesce((v_limits->>'frequency_minutes')::integer, 60);

  if v_limit <= 0 then
    raise exception 'radar_not_available' using errcode = 'P0001';
  end if;
  if new.frequency_minutes < v_frequency then
    raise exception 'radar_frequency_below_plan' using errcode = 'P0001';
  end if;

  select count(*) into v_count
  from public.radar_searches
  where store_id = new.store_id
    and deleted_at is null
    and id <> coalesce(new.id, gen_random_uuid());

  if v_count >= v_limit then
    raise exception 'radar_search_limit_reached' using errcode = 'P0001';
  end if;

  return new;
end;
$$;

revoke all on function public.enforce_radar_search_limits() from public;

drop trigger if exists enforce_radar_search_limits on public.radar_searches;
create trigger enforce_radar_search_limits
  before insert or update of store_id, frequency_minutes, deleted_at
  on public.radar_searches
  for each row execute function public.enforce_radar_search_limits();
