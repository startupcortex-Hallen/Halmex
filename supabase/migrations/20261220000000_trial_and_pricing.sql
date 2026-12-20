-- Atualiza os precos dos planos, adiciona preco riscado (promocao) e
-- provisiona o teste gratuito de 3 dias sem cartao.

alter table public.plans
  add column if not exists compare_at_price_cents integer;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'plans_compare_at_price_check'
  ) then
    alter table public.plans
      add constraint plans_compare_at_price_check
      check (compare_at_price_cents is null or compare_at_price_cents >= 0);
  end if;
end $$;

insert into public.plans (
  slug, name, price_cents, compare_at_price_cents, cycle_months, limits,
  description, checkout_url, checkout_provider, popular, active, sort_order
)
values
  (
    'trial',
    'Trial',
    0,
    null,
    0,
    '{"searches":3,"frequency_minutes":30,"imei_per_month":10,"ai_per_month":30,"ai_chat_per_month":30,"ai_ads_per_month":30,"listings":3}'::jsonb,
    '3 dias grátis, sem cartão.',
    null,
    'infinitepay',
    false,
    false,
    0
  ),
  (
    'mensal',
    'Mensal',
    2000,
    null,
    1,
    '{"searches":5,"frequency_minutes":60,"imei_per_month":10,"ai_per_month":30,"ai_chat_per_month":30,"ai_ads_per_month":30,"listings":5}'::jsonb,
    'Flexibilidade total — cancele quando quiser.',
    null,
    'infinitepay',
    false,
    true,
    1
  ),
  (
    'trimestral',
    'Trimestral',
    5000,
    6000,
    3,
    '{"searches":10,"frequency_minutes":30,"imei_per_month":30,"ai_per_month":100,"ai_chat_per_month":100,"ai_ads_per_month":100,"listings":10}'::jsonb,
    'Promoção: R$ 10 de desconto — de R$ 60 por R$ 50.',
    null,
    'infinitepay',
    false,
    true,
    2
  ),
  (
    'anual',
    'Anual',
    19200,
    24000,
    12,
    '{"searches":20,"frequency_minutes":15,"imei_per_month":100,"ai_per_month":300,"ai_chat_per_month":300,"ai_ads_per_month":300,"listings":20}'::jsonb,
    '20% de desconto — de R$ 240 por R$ 192.',
    null,
    'infinitepay',
    true,
    true,
    3
  )
on conflict (slug) do update
set name = excluded.name,
    price_cents = excluded.price_cents,
    compare_at_price_cents = excluded.compare_at_price_cents,
    cycle_months = excluded.cycle_months,
    limits = excluded.limits,
    description = excluded.description,
    checkout_url = excluded.checkout_url,
    checkout_provider = excluded.checkout_provider,
    popular = excluded.popular,
    active = excluded.active,
    sort_order = excluded.sort_order;

-- ---------------------------------------------------------------------------
-- Provisiona um teste gratuito de 3 dias (service role / edge function only)
-- ---------------------------------------------------------------------------

create or replace function public.provision_trial_signup(
  p_user_id uuid,
  p_store_name text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_plan public.plans;
  v_store public.stores;
  v_sub public.subscriptions;
  v_slug text;
  v_trial_end timestamptz := now() + interval '3 days';
begin
  if p_user_id is null then
    raise exception 'user_id is required';
  end if;

  select * into v_plan from public.plans where slug = 'trial' limit 1;
  if not found then
    raise exception 'trial plan not found';
  end if;

  if exists (
    select 1
    from public.stores
    where owner_id = p_user_id
      and deleted_at is null
  ) then
    raise exception 'trial_already_used' using errcode = 'P0001';
  end if;

  if exists (
    select 1
    from public.store_members sm
    join public.subscriptions s on s.store_id = sm.store_id
    where sm.user_id = p_user_id
  ) then
    raise exception 'trial_already_used' using errcode = 'P0001';
  end if;

  v_slug := lower(regexp_replace(
    coalesce(nullif(trim(p_store_name), ''), 'minha-loja'),
    '[^a-zA-Z0-9]+',
    '-',
    'g'
  ));
  v_slug := trim(both '-' from v_slug);
  if v_slug = '' then v_slug := 'minha-loja'; end if;
  if exists (select 1 from public.stores where slug = v_slug) then
    v_slug := v_slug || '-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 6);
  end if;

  insert into public.stores (owner_id, name, slug, owner_name, plan_slug, plan_name)
  values (
    p_user_id,
    coalesce(nullif(trim(p_store_name), ''), 'Minha loja'),
    v_slug,
    coalesce(nullif(trim(p_store_name), ''), 'Minha loja'),
    v_plan.slug,
    v_plan.name
  )
  returning * into v_store;

  insert into public.store_members (store_id, user_id, role)
  values (v_store.id, p_user_id, 'owner')
  on conflict do nothing;

  insert into public.subscriptions (
    store_id, plan_id, status, started_at, current_period_end,
    trial_ends_at, provider
  )
  values (
    v_store.id,
    v_plan.id,
    'trialing',
    now(),
    v_trial_end,
    v_trial_end,
    'trial'
  )
  returning * into v_sub;

  return jsonb_build_object(
    'store_id', v_store.id,
    'subscription_id', v_sub.id,
    'plan_id', v_plan.id,
    'plan_slug', v_plan.slug,
    'plan_name', v_plan.name,
    'trial_ends_at', v_trial_end
  );
end;
$$;

revoke all on function public.provision_trial_signup(uuid, text) from public;
revoke all on function public.provision_trial_signup(uuid, text) from anon;
revoke all on function public.provision_trial_signup(uuid, text) from authenticated;
grant execute on function public.provision_trial_signup(uuid, text) to service_role;

comment on function public.provision_trial_signup(uuid, text) is
  'Cria loja e assinatura trialing de 3 dias para um novo usuario (service role).';
