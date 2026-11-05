-- Split AI quotas between negotiation assistant and ad copy.
update public.plans
set limits = limits || jsonb_build_object(
  'ai_chat_per_month', coalesce((limits->>'ai_per_month')::integer, 0),
  'ai_ads_per_month', coalesce((limits->>'ai_per_month')::integer, 0)
);

update public.plans
set limits = limits || '{"ai_chat_per_month":10,"ai_ads_per_month":10}'::jsonb
where slug = 'trial';

create or replace function public.my_usage(p_store_id uuid)
returns table(feature text, used integer, limit_value integer, period_start date)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_limits jsonb;
  v_period date := date_trunc('month', now())::date;
begin
  if not public.has_store_role(p_store_id) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;

  select p.limits into v_limits
  from public.subscriptions s
  join public.plans p on p.id = s.plan_id
  where s.store_id = p_store_id and s.status in ('active', 'trialing', 'past_due')
  order by s.created_at desc
  limit 1;

  v_limits := coalesce(v_limits, '{"searches":1,"frequency_minutes":60,"imei_per_month":0,"ai_per_month":0,"listings":0}'::jsonb);

  return query
  select 'Busca automática'::text, coalesce(uc.used, 0), coalesce((v_limits->>'searches')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'searches' and uc.period_start = v_period
  union all
  select 'Validador de IMEI', coalesce(uc.used, 0), coalesce((v_limits->>'imei_per_month')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'imei' and uc.period_start = v_period
  union all
  select 'IA de negociação', coalesce(uc.used, 0),
    coalesce((v_limits->>'ai_chat_per_month')::integer, (v_limits->>'ai_per_month')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'ai_chat' and uc.period_start = v_period
  union all
  select 'IA de anúncio', coalesce(uc.used, 0),
    coalesce((v_limits->>'ai_ads_per_month')::integer, (v_limits->>'ai_per_month')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'ai_ads' and uc.period_start = v_period
  union all
  select 'Anúncios', coalesce(uc.used, 0), coalesce((v_limits->>'listings')::integer, 0), v_period
  from (select 1) x left join public.usage_counters uc
    on uc.store_id = p_store_id and uc.feature = 'listings' and uc.period_start = v_period;
end;
$$;

create or replace function public.consume_quota(
  p_store_id uuid,
  p_feature text,
  p_amount integer default 1
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_period date := date_trunc('month', now())::date;
  v_limit integer;
  v_used integer;
  v_limits jsonb;
  v_key text := p_feature;
begin
  if not public.has_store_role(p_store_id) and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;
  if p_amount <= 0 then raise exception 'amount must be positive'; end if;

  select p.limits into v_limits
  from public.subscriptions s
  join public.plans p on p.id = s.plan_id
  where s.store_id = p_store_id and s.status in ('active', 'trialing', 'past_due')
  order by s.created_at desc
  limit 1;

  v_limit := case
    when p_feature = 'searches' then coalesce((v_limits->>'searches')::integer, 1)
    when p_feature = 'imei' then coalesce((v_limits->>'imei_per_month')::integer, 0)
    when p_feature = 'ai_chat' then coalesce((v_limits->>'ai_chat_per_month')::integer, (v_limits->>'ai_per_month')::integer, 0)
    when p_feature = 'ai_ads' then coalesce((v_limits->>'ai_ads_per_month')::integer, (v_limits->>'ai_per_month')::integer, 0)
    when p_feature = 'ai' then coalesce((v_limits->>'ai_per_month')::integer, 0)
    when p_feature = 'listings' then coalesce((v_limits->>'listings')::integer, 0)
    else 0
  end;

  if p_feature = 'ai' then
    v_key := 'ai';
  end if;

  if v_limit <= 0 then
    raise exception 'feature not available on current plan';
  end if;

  insert into public.usage_counters (store_id, feature, period_start, used, limit_value)
  values (p_store_id, v_key, v_period, p_amount, v_limit)
  on conflict (store_id, feature, period_start) do update
    set used = public.usage_counters.used + p_amount,
        limit_value = excluded.limit_value,
        updated_at = now()
    where public.usage_counters.used + p_amount <= excluded.limit_value
  returning used into v_used;

  if v_used is null then
    raise exception 'quota exceeded for %', p_feature;
  end if;

  insert into public.usage_events (store_id, feature, amount)
  values (p_store_id, v_key, p_amount);

  return jsonb_build_object('feature', v_key, 'used', v_used, 'limit', v_limit);
end;
$$;
