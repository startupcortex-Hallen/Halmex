-- Módulo de cupons de acesso temporário.
--
-- 1) Autorização por UUID em public.coupon_admins (não usa is_platform_admin).
-- 2) Cupons, resgates e histórico promocional com RLS e RPCs transacionais.
-- 3) O acesso concedido usa a tabela central public.subscriptions
--    (provider = 'coupon'), preservando assinaturas pagas existentes.
-- 4) Validação e consumo do cupom são atômicos no banco; nenhuma duração
--    é aceita do cliente.

-- ---------------------------------------------------------------------------
-- Plano interno para assinaturas promocionais (oculto da vitrine pública)
-- ---------------------------------------------------------------------------

insert into public.plans (
  slug, name, price_cents, cycle_months, limits, description,
  checkout_url, checkout_provider, popular, active, sort_order
)
values (
  'coupon',
  'Acesso por Cupom',
  0,
  0,
  '{"searches":20,"frequency_minutes":15,"imei_per_month":100,"ai_per_month":300,"ai_chat_per_month":300,"ai_ads_per_month":300,"listings":20}'::jsonb,
  'Acesso gratuito temporário concedido por cupom promocional.',
  null,
  'infinitepay',
  false,
  false,
  0
)
on conflict (slug) do update
set name = excluded.name,
    price_cents = 0,
    cycle_months = 0,
    limits = excluded.limits,
    description = excluded.description,
    active = false;

-- ---------------------------------------------------------------------------
-- Tabelas
-- ---------------------------------------------------------------------------

create table if not exists public.coupon_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  active boolean not null default true,
  note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.coupons (
  id uuid primary key default gen_random_uuid(),
  campaign_name text not null check (char_length(btrim(campaign_name)) between 2 and 120),
  code text not null unique check (code ~ '^[A-Z0-9_-]{4,32}$'),
  duration_days integer not null check (duration_days between 1 and 3650),
  valid_from timestamptz not null default now(),
  valid_until timestamptz not null,
  max_redemptions integer not null check (max_redemptions between 1 and 1000000),
  redemptions_count integer not null default 0 check (redemptions_count >= 0),
  description text not null default '',
  status text not null default 'active'
    check (status in ('active', 'paused', 'expired', 'canceled')),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint coupons_valid_window_check check (valid_until > valid_from),
  constraint coupons_redemptions_limit_check check (redemptions_count <= max_redemptions)
);

create table if not exists public.coupon_redemptions (
  id uuid primary key default gen_random_uuid(),
  coupon_id uuid not null references public.coupons(id) on delete restrict,
  user_id uuid not null references auth.users(id) on delete cascade,
  store_id uuid references public.stores(id) on delete set null,
  subscription_id uuid unique references public.subscriptions(id) on delete set null,
  email_normalized text not null check (email_normalized = lower(btrim(email_normalized))),
  coupon_code text not null,
  campaign_name text not null,
  duration_days integer not null check (duration_days between 1 and 3650),
  redeemed_at timestamptz not null default now(),
  access_started_at timestamptz not null default now(),
  access_expires_at timestamptz not null,
  status text not null default 'active'
    check (status in ('active', 'expired', 'revoked')),
  metadata jsonb not null default '{}'::jsonb,
  constraint coupon_redemptions_unique_user unique (coupon_id, user_id),
  constraint coupon_redemptions_unique_email unique (coupon_id, email_normalized),
  constraint coupon_redemptions_window_check check (access_expires_at > access_started_at)
);

create index if not exists coupons_status_window_idx
  on public.coupons (status, valid_until, valid_from);
create index if not exists coupons_created_at_idx
  on public.coupons (created_at desc);
create index if not exists coupon_redemptions_coupon_idx
  on public.coupon_redemptions (coupon_id, redeemed_at desc);
create index if not exists coupon_redemptions_user_idx
  on public.coupon_redemptions (user_id, redeemed_at desc);
create index if not exists coupon_redemptions_store_idx
  on public.coupon_redemptions (store_id);
create index if not exists coupon_redemptions_expiry_idx
  on public.coupon_redemptions (status, access_expires_at);

drop trigger if exists set_updated_at on public.coupon_admins;
create trigger set_updated_at before update on public.coupon_admins
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.coupons;
create trigger set_updated_at before update on public.coupons
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

create or replace function public.coupon_normalize_code(p_code text)
returns text
language sql
immutable
set search_path = public
as $$
  select upper(regexp_replace(coalesce(p_code, ''), '[[:space:]]+', '', 'g'));
$$;

create or replace function public.coupon_normalize_email(p_email text)
returns text
language sql
immutable
set search_path = public
as $$
  select lower(btrim(coalesce(p_email, '')));
$$;

create or replace function public.coupon_effective_status(
  p_status text,
  p_valid_until timestamptz,
  p_valid_from timestamptz default null
)
returns text
language sql
stable
set search_path = public
as $$
  select case
    when p_status = 'canceled' then 'canceled'
    when p_status = 'paused' then 'paused'
    when p_status = 'expired' then 'expired'
    when p_valid_until < now() then 'expired'
    when p_valid_from is not null and p_valid_from > now() then 'active'
    else 'active'
  end;
$$;

create or replace function public.coupon_user_is_admin(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.coupon_admins a
    where a.user_id = p_user_id
      and a.active = true
  );
$$;

create or replace function public.is_coupon_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.coupon_user_is_admin(auth.uid());
$$;

create or replace function public.coupon_is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_coupon_admin();
$$;

create or replace function public.coupon_generate_unique_code(p_prefix text default 'HALMEX')
returns text
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_prefix text;
  v_alphabet text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_suffix text;
  v_code text;
  v_attempt integer := 0;
begin
  v_prefix := upper(regexp_replace(coalesce(p_prefix, 'HALMEX'), '[^A-Za-z0-9]', '', 'g'));
  if v_prefix = '' then
    v_prefix := 'HALMEX';
  end if;
  v_prefix := left(v_prefix, 12);

  loop
    v_attempt := v_attempt + 1;
    v_suffix := '';
    for i in 1..6 loop
      v_suffix := v_suffix || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::integer, 1);
    end loop;
    v_code := v_prefix || v_suffix;
    exit when not exists (select 1 from public.coupons c where c.code = v_code);
    if v_attempt >= 40 then
      v_code := v_prefix || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));
      exit;
    end if;
  end loop;

  return v_code;
end;
$$;

create or replace function public.coupon_grant_plan_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select id from public.plans where slug = 'coupon' limit 1;
$$;

-- Permite que a RPC transacional de cupom grave os campos de plano da loja
-- sem abrir a escrita direta para usuários autenticados.
create or replace function public.protect_store_plan_fields()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_jwt_role text := coalesce(auth.role(), '');
begin
  if current_setting('halmex.coupon_provision', true) = 'on' then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if v_jwt_role = '' or v_jwt_role = 'service_role' then
      return new;
    end if;
    if public.is_platform_admin() then
      return new;
    end if;
    if coalesce(new.plan_slug, 'trial') <> 'trial'
       or coalesce(new.plan_name, 'Trial') <> 'Trial' then
      raise exception 'not allowed to set protected store fields'
        using errcode = '42501';
    end if;
    return new;
  end if;

  if new.plan_slug is distinct from old.plan_slug
     or new.plan_name is distinct from old.plan_name
     or new.owner_id is distinct from old.owner_id then
    if v_jwt_role = '' or v_jwt_role = 'service_role' then
      return new;
    end if;
    if not public.is_platform_admin() then
      raise exception 'not allowed to change protected store fields'
        using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.coupon_audit(
  p_actor uuid,
  p_action text,
  p_entity text,
  p_entity_id text,
  p_before jsonb default null,
  p_after jsonb default null,
  p_store_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.audit_logs (
    store_id, user_id, action, entity, entity_id, before, after
  ) values (
    p_store_id, p_actor, p_action, p_entity, p_entity_id, p_before, p_after
  );
end;
$$;

revoke all on function public.coupon_audit(uuid, text, text, text, jsonb, jsonb, uuid) from public;
revoke all on function public.coupon_audit(uuid, text, text, text, jsonb, jsonb, uuid) from anon;
revoke all on function public.coupon_audit(uuid, text, text, text, jsonb, jsonb, uuid) from authenticated;
grant execute on function public.coupon_audit(uuid, text, text, text, jsonb, jsonb, uuid) to service_role;

-- ---------------------------------------------------------------------------
-- Validação pública do código (somente leitura)
-- ---------------------------------------------------------------------------

create or replace function public.coupon_precheck(
  p_code text,
  p_email text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text := public.coupon_normalize_code(p_code);
  v_email text := public.coupon_normalize_email(p_email);
  v_coupon public.coupons;
  v_attempts integer;
  v_email_available boolean := true;
  v_effective text;
  v_reason text;
  v_message text;
begin
  if v_code = '' or char_length(v_code) < 4 or char_length(v_code) > 32
     or v_code !~ '^[A-Z0-9_-]+$' then
    return jsonb_build_object(
      'valid', false,
      'reason', 'invalid_code',
      'message', 'Informe um código de cupom válido.'
    );
  end if;

  -- Rate limit simples por código/e-mail (30 tentativas por hora).
  insert into public.rate_limits (key, window_start, count)
  values (
    'coupon_precheck:' || md5(coalesce(nullif(v_email, ''), v_code)),
    date_trunc('hour', now()),
    1
  )
  on conflict (key, window_start) do update
    set count = public.rate_limits.count + 1
  returning count into v_attempts;

  if coalesce(v_attempts, 0) > 30 then
    return jsonb_build_object(
      'valid', false,
      'reason', 'rate_limited',
      'message', 'Muitas tentativas. Aguarde alguns minutos e tente novamente.'
    );
  end if;

  if v_email <> '' then
    select not exists (
      select 1 from auth.users u where lower(coalesce(u.email, '')) = v_email
    ) into v_email_available;
  end if;

  select * into v_coupon
  from public.coupons c
  where c.code = v_code
  limit 1;

  if not found then
    return jsonb_build_object(
      'valid', false,
      'reason', 'not_found',
      'message', 'Cupom não encontrado.',
      'email_available', v_email_available
    );
  end if;

  v_effective := public.coupon_effective_status(v_coupon.status, v_coupon.valid_until, v_coupon.valid_from);

  if v_effective = 'canceled' then
    v_reason := 'canceled';
    v_message := 'Este cupom foi cancelado.';
  elsif v_effective = 'paused' then
    v_reason := 'paused';
    v_message := 'Este cupom está pausado no momento.';
  elsif v_effective = 'expired' or v_coupon.valid_until <= now() then
    v_reason := 'expired';
    v_message := 'Este cupom expirou.';
  elsif v_coupon.valid_from > now() then
    v_reason := 'not_started';
    v_message := 'Este cupom ainda não está válido.';
  elsif v_coupon.redemptions_count >= v_coupon.max_redemptions then
    v_reason := 'limit_reached';
    v_message := 'Este cupom já atingiu o limite de resgates.';
  end if;

  if v_reason is not null then
    return jsonb_build_object(
      'valid', false,
      'reason', v_reason,
      'message', v_message,
      'code', v_coupon.code,
      'campaign_name', v_coupon.campaign_name,
      'duration_days', v_coupon.duration_days,
      'valid_from', v_coupon.valid_from,
      'valid_until', v_coupon.valid_until,
      'remaining_redemptions', greatest(v_coupon.max_redemptions - v_coupon.redemptions_count, 0),
      'email_available', v_email_available
    );
  end if;

  return jsonb_build_object(
    'valid', true,
    'reason', null,
    'message', 'Cupom válido!',
    'code', v_coupon.code,
    'campaign_name', v_coupon.campaign_name,
    'duration_days', v_coupon.duration_days,
    'valid_from', v_coupon.valid_from,
    'valid_until', v_coupon.valid_until,
    'remaining_redemptions', greatest(v_coupon.max_redemptions - v_coupon.redemptions_count, 0),
    'email_available', v_email_available
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Resgate atômico (cadastro por cupom e renovação após expiração)
-- ---------------------------------------------------------------------------

create or replace function public.redeem_coupon(p_code text default null)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_user record;
  v_code text;
  v_email text;
  v_coupon public.coupons;
  v_coupon_after public.coupons;
  v_plan public.plans;
  v_store public.stores;
  v_profile_name text;
  v_store_name text;
  v_slug text;
  v_expires timestamptz;
  v_redemption_id uuid := gen_random_uuid();
  v_sub_id uuid;
  v_existing record;
  v_effective text;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  -- Serializa resgates do mesmo usuário (evita dois cupons simultâneos).
  perform pg_advisory_xact_lock(hashtext('coupon_redeem_user:' || v_uid::text)::bigint);

  select u.id, u.email, u.email_confirmed_at, u.raw_user_meta_data as meta
  into v_user
  from auth.users u
  where u.id = v_uid;
  if not found then
    raise exception 'user_not_found' using errcode = 'P0001';
  end if;
  if v_user.email_confirmed_at is null then
    raise exception 'email_not_confirmed' using errcode = 'P0001';
  end if;

  v_email := public.coupon_normalize_email(v_user.email);
  if v_email = '' then
    raise exception 'invalid_email' using errcode = 'P0001';
  end if;

  v_code := public.coupon_normalize_code(
    coalesce(nullif(btrim(p_code), ''), v_user.meta->>'coupon_code')
  );
  if v_code = '' then
    raise exception 'coupon_code_required' using errcode = 'P0001';
  end if;

  -- Trava global por cupom: garante limite e unicidade sob concorrência.
  select * into v_coupon
  from public.coupons c
  where c.code = v_code
  for update;
  if not found then
    raise exception 'coupon_not_found' using errcode = 'P0001';
  end if;

  v_effective := public.coupon_effective_status(v_coupon.status, v_coupon.valid_until, v_coupon.valid_from);
  if v_effective <> 'active' then
    if v_effective = 'expired' then
      raise exception 'coupon_expired' using errcode = 'P0001';
    elsif v_effective = 'paused' then
      raise exception 'coupon_paused' using errcode = 'P0001';
    elsif v_effective = 'canceled' then
      raise exception 'coupon_canceled' using errcode = 'P0001';
    end if;
    raise exception 'coupon_inactive' using errcode = 'P0001';
  end if;
  if v_coupon.valid_from > now() then
    raise exception 'coupon_not_started' using errcode = 'P0001';
  end if;
  if v_coupon.valid_until <= now() then
    raise exception 'coupon_expired' using errcode = 'P0001';
  end if;
  if v_coupon.redemptions_count >= v_coupon.max_redemptions then
    raise exception 'coupon_limit_reached' using errcode = 'P0001';
  end if;

  select 1 into v_existing
  from public.coupon_redemptions r
  where r.coupon_id = v_coupon.id
    and (r.user_id = v_uid or r.email_normalized = v_email)
  limit 1;
  if found then
    if exists (
      select 1 from public.coupon_redemptions r
      where r.coupon_id = v_coupon.id and r.user_id = v_uid
    ) then
      raise exception 'coupon_already_used_by_user' using errcode = 'P0001';
    end if;
    raise exception 'coupon_already_used_by_email' using errcode = 'P0001';
  end if;

  -- Localiza a loja do usuário (novo cadastro ainda não tem loja).
  select * into v_store
  from public.stores st
  where st.owner_id = v_uid
    and st.deleted_at is null
  order by st.created_at asc
  limit 1;

  if not found then
    select st.* into v_store
    from public.store_members sm
    join public.stores st on st.id = sm.store_id
    where sm.user_id = v_uid
      and st.deleted_at is null
    order by st.created_at asc
    limit 1;
  end if;

  if found then
    if exists (
      select 1 from public.subscriptions s
      where s.store_id = v_store.id
        and s.status in ('active', 'trialing', 'past_due')
        and (s.current_period_end is null or s.current_period_end > now())
    ) then
      raise exception 'active_access_exists' using errcode = 'P0001';
    end if;
  end if;

  select p.* into v_plan from public.plans p where p.slug = 'coupon' limit 1;
  if not found then
    raise exception 'coupon_plan_not_found' using errcode = 'P0001';
  end if;

  v_profile_name := coalesce(
    nullif(btrim((select p.name from public.profiles p where p.user_id = v_uid)), ''),
    nullif(btrim(v_user.meta->>'full_name'), ''),
    nullif(btrim(v_user.meta->>'name'), ''),
    split_part(v_email, '@', 1)
  );
  v_store_name := coalesce(
    nullif(btrim(v_user.meta->>'store_name'), ''),
    nullif(btrim(v_store.name), ''),
    v_profile_name,
    'Minha loja'
  );

  perform set_config('halmex.coupon_provision', 'on', true);

  if v_store.id is null then
    v_slug := lower(regexp_replace(v_store_name, '[^a-zA-Z0-9]+', '-', 'g'));
    v_slug := trim(both '-' from v_slug);
    if v_slug = '' then v_slug := 'minha-loja'; end if;
    if exists (select 1 from public.stores st where st.slug = v_slug) then
      v_slug := v_slug || '-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 6);
    end if;

    insert into public.stores (
      owner_id, name, slug, owner_name, plan_slug, plan_name
    ) values (
      v_uid,
      v_store_name,
      v_slug,
      v_profile_name,
      v_plan.slug,
      v_plan.name
    )
    returning * into v_store;

    insert into public.store_members (store_id, user_id, role)
    values (v_store.id, v_uid, 'owner')
    on conflict do nothing;
  end if;

  -- Limpa apenas assinaturas já vencidas; assinatura paga ativa foi barrada acima.
  update public.subscriptions s
  set status = 'expired', updated_at = now()
  where s.store_id = v_store.id
    and s.status in ('active', 'trialing', 'past_due')
    and s.current_period_end is not null
    and s.current_period_end <= now();

  v_expires := now() + make_interval(days => v_coupon.duration_days);

  insert into public.subscriptions (
    store_id, plan_id, status, started_at, current_period_end,
    trial_ends_at, canceled_at, provider, provider_subscription_id
  ) values (
    v_store.id,
    v_plan.id,
    'active',
    now(),
    v_expires,
    null,
    null,
    'coupon',
    'coupon:' || v_redemption_id::text
  )
  returning id into v_sub_id;

  insert into public.coupon_redemptions (
    id, coupon_id, user_id, store_id, subscription_id, email_normalized,
    coupon_code, campaign_name, duration_days, redeemed_at,
    access_started_at, access_expires_at, status, metadata
  ) values (
    v_redemption_id,
    v_coupon.id,
    v_uid,
    v_store.id,
    v_sub_id,
    v_email,
    v_coupon.code,
    v_coupon.campaign_name,
    v_coupon.duration_days,
    now(),
    now(),
    v_expires,
    'active',
    jsonb_build_object('grant_type', 'coupon', 'plan_slug', v_plan.slug)
  );

  update public.coupons c
  set redemptions_count = c.redemptions_count + 1,
      updated_at = now()
  where c.id = v_coupon.id
  returning * into v_coupon_after;

  update public.stores st
  set plan_slug = v_plan.slug, plan_name = v_plan.name, updated_at = now()
  where st.id = v_store.id;

  perform public.coupon_audit(
    v_uid,
    'coupon_redeem',
    'coupon_redemption',
    v_redemption_id::text,
    null,
    jsonb_build_object(
      'coupon_id', v_coupon.id,
      'coupon_code', v_coupon.code,
      'campaign_name', v_coupon.campaign_name,
      'store_id', v_store.id,
      'subscription_id', v_sub_id,
      'duration_days', v_coupon.duration_days,
      'access_expires_at', v_expires
    ),
    v_store.id
  );

  perform set_config('halmex.coupon_provision', 'off', true);

  return jsonb_build_object(
    'ok', true,
    'redemption_id', v_redemption_id,
    'store_id', v_store.id,
    'subscription_id', v_sub_id,
    'plan_slug', v_plan.slug,
    'plan_name', v_plan.name,
    'coupon_code', v_coupon.code,
    'campaign_name', v_coupon.campaign_name,
    'duration_days', v_coupon.duration_days,
    'access_started_at', now(),
    'access_expires_at', v_expires,
    'redemptions_count', v_coupon_after.redemptions_count,
    'remaining_redemptions', greatest(v_coupon_after.max_redemptions - v_coupon_after.redemptions_count, 0)
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Administração de cupons (somente public.coupon_admins)
-- ---------------------------------------------------------------------------

create or replace function public.coupon_admin_generate_code(p_prefix text default 'HALMEX')
returns text
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_coupon_admin() then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  return public.coupon_generate_unique_code(p_prefix);
end;
$$;

create or replace function public.coupon_admin_create(
  p_campaign_name text,
  p_duration_days integer,
  p_valid_from timestamptz,
  p_valid_until timestamptz,
  p_max_redemptions integer,
  p_code text default null,
  p_description text default ''
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_name text := btrim(coalesce(p_campaign_name, ''));
  v_code text;
  v_coupon public.coupons;
  v_now timestamptz := now();
  v_from timestamptz := coalesce(p_valid_from, now());
  v_until timestamptz := p_valid_until;
begin
  if not public.is_coupon_admin() then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if char_length(v_name) < 2 or char_length(v_name) > 120 then
    raise exception 'invalid_campaign_name' using errcode = 'P0001';
  end if;
  if p_duration_days is null or p_duration_days < 1 or p_duration_days > 3650 then
    raise exception 'invalid_duration_days' using errcode = 'P0001';
  end if;
  if p_max_redemptions is null or p_max_redemptions < 1 or p_max_redemptions > 1000000 then
    raise exception 'invalid_max_redemptions' using errcode = 'P0001';
  end if;
  if v_until is null then
    raise exception 'invalid_valid_until' using errcode = 'P0001';
  end if;
  if v_from < v_now - interval '5 minutes' then
    v_from := v_now;
  end if;
  if v_until <= v_from then
    raise exception 'invalid_valid_window' using errcode = 'P0001';
  end if;

  v_code := public.coupon_normalize_code(p_code);
  if v_code = '' then
    v_code := public.coupon_generate_unique_code('HALMEX');
  end if;
  if char_length(v_code) < 4 or char_length(v_code) > 32 or v_code !~ '^[A-Z0-9_-]+$' then
    raise exception 'invalid_code' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.coupons c where c.code = v_code) then
    raise exception 'coupon_code_exists' using errcode = 'P0001';
  end if;

  insert into public.coupons (
    campaign_name, code, duration_days, valid_from, valid_until,
    max_redemptions, description, status, created_by
  ) values (
    v_name, v_code, p_duration_days, v_from, v_until,
    p_max_redemptions, btrim(coalesce(p_description, '')), 'active', v_uid
  )
  returning * into v_coupon;

  perform public.coupon_audit(
    v_uid,
    'coupon_create',
    'coupon',
    v_coupon.id::text,
    null,
    to_jsonb(v_coupon)
  );

  return to_jsonb(v_coupon) || jsonb_build_object(
    'effective_status', public.coupon_effective_status(v_coupon.status, v_coupon.valid_until, v_coupon.valid_from),
    'remaining_redemptions', greatest(v_coupon.max_redemptions - v_coupon.redemptions_count, 0)
  );
end;
$$;

create or replace function public.coupon_admin_update(
  p_coupon_id uuid,
  p_campaign_name text default null,
  p_code text default null,
  p_duration_days integer default null,
  p_valid_from timestamptz default null,
  p_valid_until timestamptz default null,
  p_max_redemptions integer default null,
  p_description text default null,
  p_status text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_before public.coupons;
  v_after public.coupons;
  v_name text;
  v_code text;
  v_from timestamptz;
  v_until timestamptz;
  v_status text;
begin
  if not public.is_coupon_admin() then
    raise exception 'forbidden' using errcode = '42501';
  end if;

  select * into v_before from public.coupons c where c.id = p_coupon_id for update;
  if not found then
    raise exception 'coupon_not_found' using errcode = 'P0001';
  end if;

  v_name := coalesce(nullif(btrim(coalesce(p_campaign_name, '')), ''), v_before.campaign_name);
  if char_length(v_name) < 2 or char_length(v_name) > 120 then
    raise exception 'invalid_campaign_name' using errcode = 'P0001';
  end if;

  v_code := coalesce(nullif(public.coupon_normalize_code(p_code), ''), v_before.code);
  if v_code <> v_before.code then
    if v_before.redemptions_count > 0 then
      raise exception 'coupon_code_locked' using errcode = 'P0001';
    end if;
    if char_length(v_code) < 4 or char_length(v_code) > 32 or v_code !~ '^[A-Z0-9_-]+$' then
      raise exception 'invalid_code' using errcode = 'P0001';
    end if;
    if exists (select 1 from public.coupons c where c.code = v_code and c.id <> v_before.id) then
      raise exception 'coupon_code_exists' using errcode = 'P0001';
    end if;
  end if;

  if p_duration_days is not null and (p_duration_days < 1 or p_duration_days > 3650) then
    raise exception 'invalid_duration_days' using errcode = 'P0001';
  end if;
  if p_max_redemptions is not null then
    if p_max_redemptions < 1 or p_max_redemptions > 1000000 then
      raise exception 'invalid_max_redemptions' using errcode = 'P0001';
    end if;
    if p_max_redemptions < v_before.redemptions_count then
      raise exception 'max_redemptions_below_used' using errcode = 'P0001';
    end if;
  end if;

  v_from := coalesce(p_valid_from, v_before.valid_from);
  v_until := coalesce(p_valid_until, v_before.valid_until);
  if v_until <= v_from then
    raise exception 'invalid_valid_window' using errcode = 'P0001';
  end if;

  v_status := coalesce(nullif(btrim(lower(coalesce(p_status, ''))), ''), v_before.status);
  if v_status not in ('active', 'paused', 'canceled', 'expired') then
    raise exception 'invalid_status' using errcode = 'P0001';
  end if;
  if v_before.status = 'canceled' and v_status <> 'canceled' then
    raise exception 'coupon_canceled_final' using errcode = 'P0001';
  end if;

  update public.coupons c
  set campaign_name = v_name,
      code = v_code,
      duration_days = coalesce(p_duration_days, c.duration_days),
      valid_from = v_from,
      valid_until = v_until,
      max_redemptions = coalesce(p_max_redemptions, c.max_redemptions),
      description = coalesce(p_description, c.description),
      status = v_status,
      updated_at = now()
  where c.id = v_before.id
  returning * into v_after;

  perform public.coupon_audit(
    v_uid,
    'coupon_update',
    'coupon',
    v_after.id::text,
    to_jsonb(v_before),
    to_jsonb(v_after)
  );

  return to_jsonb(v_after) || jsonb_build_object(
    'effective_status', public.coupon_effective_status(v_after.status, v_after.valid_until, v_after.valid_from),
    'remaining_redemptions', greatest(v_after.max_redemptions - v_after.redemptions_count, 0)
  );
end;
$$;

create or replace function public.coupon_admin_set_status(
  p_coupon_id uuid,
  p_status text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_before public.coupons;
  v_after public.coupons;
  v_status text := lower(btrim(coalesce(p_status, '')));
begin
  if not public.is_coupon_admin() then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if v_status not in ('active', 'paused', 'canceled') then
    raise exception 'invalid_status' using errcode = 'P0001';
  end if;

  select * into v_before from public.coupons c where c.id = p_coupon_id for update;
  if not found then
    raise exception 'coupon_not_found' using errcode = 'P0001';
  end if;
  if v_before.status = 'canceled' and v_status <> 'canceled' then
    raise exception 'coupon_canceled_final' using errcode = 'P0001';
  end if;

  update public.coupons c
  set status = v_status, updated_at = now()
  where c.id = v_before.id
  returning * into v_after;

  perform public.coupon_audit(
    v_uid,
    'coupon_status',
    'coupon',
    v_after.id::text,
    to_jsonb(v_before),
    to_jsonb(v_after)
  );

  return to_jsonb(v_after) || jsonb_build_object(
    'effective_status', public.coupon_effective_status(v_after.status, v_after.valid_until, v_after.valid_from),
    'remaining_redemptions', greatest(v_after.max_redemptions - v_after.redemptions_count, 0)
  );
end;
$$;

create or replace function public.coupon_admin_list(
  p_search text default '',
  p_status text default 'all',
  p_coupon_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_search text := lower(btrim(coalesce(p_search, '')));
  v_status text := lower(btrim(coalesce(p_status, 'all')));
  v_result jsonb;
begin
  if not public.is_coupon_admin() then
    raise exception 'forbidden' using errcode = '42501';
  end if;

  -- Reflete o vencimento no status armazenado ao consultar.
  update public.coupons c
  set status = 'expired', updated_at = now()
  where c.status = 'active' and c.valid_until <= now();

  select coalesce(jsonb_agg(item order by created_at desc), '[]'::jsonb)
  into v_result
  from (
    select
      c.created_at,
      to_jsonb(c) || jsonb_build_object(
        'effective_status', public.coupon_effective_status(c.status, c.valid_until, c.valid_from),
        'remaining_redemptions', greatest(c.max_redemptions - c.redemptions_count, 0),
        'active_grants', (
          select count(*)::int from public.coupon_redemptions r
          where r.coupon_id = c.id and r.status = 'active' and r.access_expires_at > now()
        ),
        'expired_grants', (
          select count(*)::int from public.coupon_redemptions r
          where r.coupon_id = c.id and (r.status <> 'active' or r.access_expires_at <= now())
        ),
        'converted_count', (
          select count(*)::int from public.coupon_redemptions r
          where r.coupon_id = c.id
            and r.store_id is not null
            and exists (
              select 1 from public.subscriptions s2
              where s2.store_id = r.store_id
                and s2.provider not in ('coupon', 'trial')
                and s2.created_at >= r.redeemed_at
            )
        )
      ) as item
    from public.coupons c
    where (p_coupon_id is null or c.id = p_coupon_id)
      and (
        v_search = ''
        or position(v_search in lower(c.campaign_name)) > 0
        or position(v_search in lower(c.code)) > 0
        or position(v_search in lower(c.description)) > 0
      )
      and (
        v_status = 'all'
        or (v_status = 'unused' and c.redemptions_count = 0)
        or (v_status <> 'unused' and public.coupon_effective_status(c.status, c.valid_until, c.valid_from) = v_status)
      )
  ) q;

  return v_result;
end;
$$;

create or replace function public.coupon_admin_redemptions(
  p_search text default '',
  p_status text default 'all',
  p_coupon_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_search text := lower(btrim(coalesce(p_search, '')));
  v_status text := lower(btrim(coalesce(p_status, 'all')));
  v_result jsonb;
begin
  if not public.is_coupon_admin() then
    raise exception 'forbidden' using errcode = '42501';
  end if;

  update public.coupon_redemptions r
  set status = 'expired'
  where r.status = 'active' and r.access_expires_at <= now();

  select coalesce(jsonb_agg(item order by redeemed_at desc), '[]'::jsonb)
  into v_result
  from (
    select
      r.redeemed_at,
      jsonb_build_object(
        'id', r.id,
        'coupon_id', r.coupon_id,
        'coupon_code', coalesce(c.code, r.coupon_code),
        'campaign_name', coalesce(c.campaign_name, r.campaign_name),
        'user_id', r.user_id,
        'email', coalesce(p.email, ''),
        'store_id', r.store_id,
        'store_name', coalesce(st.name, ''),
        'redeemed_at', r.redeemed_at,
        'access_started_at', r.access_started_at,
        'access_expires_at', r.access_expires_at,
        'duration_days', r.duration_days,
        'status', case
          when r.status = 'revoked' then 'revoked'
          when r.access_expires_at <= now() then 'expired'
          else 'active'
        end,
        'converted_to_paid', (
          r.store_id is not null and exists (
            select 1 from public.subscriptions s2
            where s2.store_id = r.store_id
              and s2.provider not in ('coupon', 'trial')
              and s2.created_at >= r.redeemed_at
          )
        ),
        'has_active_paid', (
          r.store_id is not null and exists (
            select 1 from public.subscriptions s2
            where s2.store_id = r.store_id
              and s2.provider not in ('coupon', 'trial')
              and s2.status in ('active', 'trialing', 'past_due')
              and (s2.current_period_end is null or s2.current_period_end > now())
          )
        )
      ) as item
    from public.coupon_redemptions r
    join public.coupons c on c.id = r.coupon_id
    left join public.profiles p on p.user_id = r.user_id
    left join public.stores st on st.id = r.store_id
    where (p_coupon_id is null or r.coupon_id = p_coupon_id)
      and (
        v_search = ''
        or position(v_search in lower(coalesce(st.name, ''))) > 0
        or position(v_search in lower(coalesce(p.email, ''))) > 0
        or position(v_search in lower(coalesce(c.code, r.coupon_code))) > 0
        or position(v_search in lower(coalesce(c.campaign_name, r.campaign_name))) > 0
      )
      and (
        v_status = 'all'
        or (v_status = 'active' and r.status = 'active' and r.access_expires_at > now())
        or (v_status = 'expired' and (r.status <> 'active' or r.access_expires_at <= now()))
        or (v_status = 'paid' and r.store_id is not null and exists (
          select 1 from public.subscriptions s2
          where s2.store_id = r.store_id
            and s2.provider not in ('coupon', 'trial')
            and s2.created_at >= r.redeemed_at
        ))
      )
  ) q;

  return v_result;
end;
$$;

create or replace function public.coupon_admin_stats()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_total_coupons integer;
  v_active_coupons integer;
  v_total_redemptions integer;
  v_total_people integer;
  v_active_accesses integer;
  v_expired_accesses integer;
  v_paid_conversions integer;
  v_still_using integer;
  v_campaigns jsonb;
begin
  if not public.is_coupon_admin() then
    raise exception 'forbidden' using errcode = '42501';
  end if;

  update public.coupons c
  set status = 'expired', updated_at = now()
  where c.status = 'active' and c.valid_until <= now();

  update public.coupon_redemptions r
  set status = 'expired'
  where r.status = 'active' and r.access_expires_at <= now();

  select count(*)::int,
         count(*) filter (
           where public.coupon_effective_status(c.status, c.valid_until, c.valid_from) = 'active'
         )::int
  into v_total_coupons, v_active_coupons
  from public.coupons c;

  select count(*)::int, count(distinct r.user_id)::int
  into v_total_redemptions, v_total_people
  from public.coupon_redemptions r;

  select
    count(*) filter (where r.status = 'active' and r.access_expires_at > now())::int,
    count(*) filter (where r.status <> 'active' or r.access_expires_at <= now())::int,
    count(*) filter (
      where r.store_id is not null and exists (
        select 1 from public.subscriptions s2
        where s2.store_id = r.store_id
          and s2.provider not in ('coupon', 'trial')
          and s2.created_at >= r.redeemed_at
      )
    )::int
  into v_active_accesses, v_expired_accesses, v_paid_conversions
  from public.coupon_redemptions r;

  select count(distinct r.store_id)::int
  into v_still_using
  from public.coupon_redemptions r
  where r.store_id is not null
    and exists (
      select 1 from public.subscriptions s
      where s.store_id = r.store_id
        and s.status in ('active', 'trialing', 'past_due')
        and (s.current_period_end is null or s.current_period_end > now())
    );

  select coalesce(jsonb_agg(item order by campaign_name), '[]'::jsonb)
  into v_campaigns
  from (
    select
      c.campaign_name,
      c.code,
      jsonb_build_object(
        'coupon_id', c.id,
        'campaign_name', c.campaign_name,
        'code', c.code,
        'effective_status', public.coupon_effective_status(c.status, c.valid_until, c.valid_from),
        'redemptions', c.redemptions_count,
        'max_redemptions', c.max_redemptions,
        'active_accesses', (
          select count(*)::int from public.coupon_redemptions r
          where r.coupon_id = c.id and r.status = 'active' and r.access_expires_at > now()
        ),
        'expired_accesses', (
          select count(*)::int from public.coupon_redemptions r
          where r.coupon_id = c.id and (r.status <> 'active' or r.access_expires_at <= now())
        ),
        'paid_conversions', (
          select count(*)::int from public.coupon_redemptions r
          where r.coupon_id = c.id
            and r.store_id is not null
            and exists (
              select 1 from public.subscriptions s2
              where s2.store_id = r.store_id
                and s2.provider not in ('coupon', 'trial')
                and s2.created_at >= r.redeemed_at
            )
        ),
        'still_using', (
          select count(distinct r.store_id)::int from public.coupon_redemptions r
          where r.coupon_id = c.id
            and r.store_id is not null
            and exists (
              select 1 from public.subscriptions s
              where s.store_id = r.store_id
                and s.status in ('active', 'trialing', 'past_due')
                and (s.current_period_end is null or s.current_period_end > now())
            )
        )
      ) as item
    from public.coupons c
  ) q;

  return jsonb_build_object(
    'total_coupons', v_total_coupons,
    'active_coupons', v_active_coupons,
    'total_redemptions', v_total_redemptions,
    'total_people', v_total_people,
    'active_accesses', v_active_accesses,
    'expired_accesses', v_expired_accesses,
    'paid_conversions', v_paid_conversions,
    'still_using', v_still_using,
    'campaigns', v_campaigns
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Expiração automática de cupons e resgates
-- ---------------------------------------------------------------------------

create or replace function public.expire_coupons()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_coupons integer := 0;
  v_redemptions integer := 0;
begin
  update public.coupons c
  set status = 'expired', updated_at = now()
  where c.status = 'active' and c.valid_until <= now();
  get diagnostics v_coupons = row_count;

  update public.coupon_redemptions r
  set status = 'expired'
  where r.status = 'active' and r.access_expires_at <= now();
  get diagnostics v_redemptions = row_count;

  return v_coupons + v_redemptions;
end;
$$;

revoke all on function public.expire_coupons() from public;
revoke all on function public.expire_coupons() from anon;
revoke all on function public.expire_coupons() from authenticated;
grant execute on function public.expire_coupons() to service_role;

do $$
declare
  v_job record;
begin
  if not exists (select 1 from pg_extension where extname = 'pg_cron') then
    return;
  end if;

  for v_job in
    select jobid from cron.job where jobname = 'halmex-expire-coupons'
  loop
    perform cron.unschedule(v_job.jobid);
  end loop;

  perform cron.schedule(
    'halmex-expire-coupons',
    '*/15 * * * *',
    'select public.expire_coupons()'
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Backend: cotas e uso exigem assinatura/concessão válida dentro do período
-- ---------------------------------------------------------------------------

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
  where s.store_id = p_store_id
    and s.status in ('active', 'trialing', 'past_due')
    and (s.current_period_end is null or s.current_period_end > now())
  order by s.created_at desc
  limit 1;

  v_limits := coalesce(v_limits, '{"searches":0,"frequency_minutes":60,"imei_per_month":0,"ai_per_month":0,"ai_chat_per_month":0,"ai_ads_per_month":0,"listings":0}'::jsonb);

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
  where s.store_id = p_store_id
    and s.status in ('active', 'trialing', 'past_due')
    and (s.current_period_end is null or s.current_period_end > now())
  order by s.created_at desc
  limit 1;

  if v_limits is null then
    raise exception 'subscription required';
  end if;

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

-- ---------------------------------------------------------------------------
-- RLS e privilégios
-- ---------------------------------------------------------------------------

alter table public.coupon_admins enable row level security;
alter table public.coupons enable row level security;
alter table public.coupon_redemptions enable row level security;

drop policy if exists coupon_admins_select_self on public.coupon_admins;
create policy coupon_admins_select_self on public.coupon_admins
  for select using (user_id = auth.uid() or public.is_coupon_admin());

drop policy if exists coupons_select_admin on public.coupons;
create policy coupons_select_admin on public.coupons
  for select using (public.is_coupon_admin());

drop policy if exists coupon_redemptions_select_admin on public.coupon_redemptions;
create policy coupon_redemptions_select_admin on public.coupon_redemptions
  for select using (public.is_coupon_admin());

drop policy if exists coupon_redemptions_select_self on public.coupon_redemptions;
create policy coupon_redemptions_select_self on public.coupon_redemptions
  for select using (user_id = auth.uid());

-- Nenhuma escrita direta: mutações somente via RPCs security definer.
revoke all on table public.coupon_admins from public;
revoke all on table public.coupon_admins from anon;
revoke all on table public.coupon_admins from authenticated;
grant select on table public.coupon_admins to authenticated;

revoke all on table public.coupons from public;
revoke all on table public.coupons from anon;
revoke all on table public.coupons from authenticated;
grant select on table public.coupons to authenticated;

revoke all on table public.coupon_redemptions from public;
revoke all on table public.coupon_redemptions from anon;
revoke all on table public.coupon_redemptions from authenticated;
grant select on table public.coupon_redemptions to authenticated;

revoke all on function public.coupon_normalize_code(text) from public;
grant execute on function public.coupon_normalize_code(text) to authenticated, service_role;

revoke all on function public.coupon_normalize_email(text) from public;
grant execute on function public.coupon_normalize_email(text) to authenticated, service_role;

revoke all on function public.coupon_effective_status(text, timestamptz, timestamptz) from public;
grant execute on function public.coupon_effective_status(text, timestamptz, timestamptz) to authenticated, service_role;

revoke all on function public.coupon_user_is_admin(uuid) from public;
revoke all on function public.coupon_user_is_admin(uuid) from anon;
revoke all on function public.coupon_user_is_admin(uuid) from authenticated;
grant execute on function public.coupon_user_is_admin(uuid) to service_role;

revoke all on function public.is_coupon_admin() from public;
revoke all on function public.is_coupon_admin() from anon;
grant execute on function public.is_coupon_admin() to authenticated, service_role;

revoke all on function public.coupon_is_admin() from public;
revoke all on function public.coupon_is_admin() from anon;
grant execute on function public.coupon_is_admin() to authenticated, service_role;

revoke all on function public.coupon_generate_unique_code(text) from public;
revoke all on function public.coupon_generate_unique_code(text) from anon;
revoke all on function public.coupon_generate_unique_code(text) from authenticated;
grant execute on function public.coupon_generate_unique_code(text) to service_role;

revoke all on function public.coupon_grant_plan_id() from public;
revoke all on function public.coupon_grant_plan_id() from anon;
revoke all on function public.coupon_grant_plan_id() from authenticated;
grant execute on function public.coupon_grant_plan_id() to service_role;

revoke all on function public.coupon_precheck(text, text) from public;
revoke all on function public.coupon_precheck(text, text) from anon;
revoke all on function public.coupon_precheck(text, text) from authenticated;
grant execute on function public.coupon_precheck(text, text) to anon, authenticated, service_role;

revoke all on function public.redeem_coupon(text) from public;
revoke all on function public.redeem_coupon(text) from anon;
grant execute on function public.redeem_coupon(text) to authenticated, service_role;

revoke all on function public.coupon_admin_generate_code(text) from public;
revoke all on function public.coupon_admin_generate_code(text) from anon;
grant execute on function public.coupon_admin_generate_code(text) to authenticated, service_role;

revoke all on function public.coupon_admin_create(text, integer, timestamptz, timestamptz, integer, text, text) from public;
revoke all on function public.coupon_admin_create(text, integer, timestamptz, timestamptz, integer, text, text) from anon;
grant execute on function public.coupon_admin_create(text, integer, timestamptz, timestamptz, integer, text, text) to authenticated, service_role;

revoke all on function public.coupon_admin_update(uuid, text, text, integer, timestamptz, timestamptz, integer, text, text) from public;
revoke all on function public.coupon_admin_update(uuid, text, text, integer, timestamptz, timestamptz, integer, text, text) from anon;
grant execute on function public.coupon_admin_update(uuid, text, text, integer, timestamptz, timestamptz, integer, text, text) to authenticated, service_role;

revoke all on function public.coupon_admin_set_status(uuid, text) from public;
revoke all on function public.coupon_admin_set_status(uuid, text) from anon;
grant execute on function public.coupon_admin_set_status(uuid, text) to authenticated, service_role;

revoke all on function public.coupon_admin_list(text, text, uuid) from public;
revoke all on function public.coupon_admin_list(text, text, uuid) from anon;
grant execute on function public.coupon_admin_list(text, text, uuid) to authenticated, service_role;

revoke all on function public.coupon_admin_redemptions(text, text, uuid) from public;
revoke all on function public.coupon_admin_redemptions(text, text, uuid) from anon;
grant execute on function public.coupon_admin_redemptions(text, text, uuid) to authenticated, service_role;

revoke all on function public.coupon_admin_stats() from public;
revoke all on function public.coupon_admin_stats() from anon;
grant execute on function public.coupon_admin_stats() to authenticated, service_role;

comment on table public.coupon_admins is
  'Contas autorizadas por UUID a gerenciar cupons. Insira via SQL/service_role.';
comment on table public.coupons is
  'Cupons de acesso temporário; o limite de resgates é global por cupom.';
comment on table public.coupon_redemptions is
  'Histórico imutável de concessões promocionais vinculadas às assinaturas (provider=coupon).';
