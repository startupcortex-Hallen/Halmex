-- Pay-first signup, InfinitePay checkout and plan-included internal products.
-- 1) pending_signups holds checkout attempts created before the account exists.
-- 2) provision_paid_signup creates the store/subscription only after payment.
-- 3) VIP suppliers are included for active subscribers.
-- 4) Paid Academy courses stay one-time purchases, but require an active plan.

-- ---------------------------------------------------------------------------
-- Plans: allow InfinitePay as a checkout provider
-- ---------------------------------------------------------------------------

alter table public.plans
  drop constraint if exists plans_checkout_provider_check;

alter table public.plans
  add constraint plans_checkout_provider_check
  check (checkout_provider in ('kiwify', 'mercadopago', 'manual', 'infinitepay'));

-- ---------------------------------------------------------------------------
-- Pending signups / checkouts (server-side only)
-- ---------------------------------------------------------------------------

create table if not exists public.pending_signups (
  id uuid primary key default gen_random_uuid(),
  order_nsu text not null unique,
  provider text not null check (provider in ('infinitepay', 'mercadopago')),
  purchase_type text not null default 'signup'
    check (purchase_type in ('signup', 'renewal', 'course')),
  email text not null,
  store_name text not null default '',
  customer_name text,
  phone text,
  plan_id uuid references public.plans(id) on delete restrict,
  plan_slug text not null default '',
  course_id uuid references public.academy_courses(id) on delete set null,
  amount_cents integer not null check (amount_cents > 0),
  currency text not null default 'BRL',
  status text not null default 'pending'
    check (status in ('pending', 'paid', 'completed', 'failed', 'expired', 'canceled', 'refunded')),
  checkout_url text,
  provider_preference_id text,
  provider_payment_id text,
  invoice_slug text,
  capture_method text,
  environment text not null default 'production',
  paid_amount_cents integer,
  paid_at timestamptz,
  expires_at timestamptz,
  user_id uuid references auth.users(id) on delete set null,
  store_id uuid references public.stores(id) on delete set null,
  subscription_id uuid references public.subscriptions(id) on delete set null,
  order_id uuid,
  provisioning_attempts integer not null default 0,
  last_error text,
  raw_payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  completed_at timestamptz
);

create index if not exists pending_signups_status_idx
  on public.pending_signups (status, created_at desc);

create index if not exists pending_signups_email_idx
  on public.pending_signups (lower(email), created_at desc);

create index if not exists pending_signups_store_idx
  on public.pending_signups (store_id, created_at desc);

create unique index if not exists pending_signups_provider_payment_unique
  on public.pending_signups (provider, provider_payment_id)
  where provider_payment_id is not null;

alter table public.pending_signups enable row level security;

revoke all on table public.pending_signups from public;
revoke all on table public.pending_signups from anon;
revoke all on table public.pending_signups from authenticated;
grant all on table public.pending_signups to service_role;

drop trigger if exists set_updated_at on public.pending_signups;
create trigger set_updated_at before update on public.pending_signups
  for each row execute function public.set_updated_at();

-- Additional idempotency guard for InfinitePay subscriptions.
create unique index if not exists subscriptions_infinitepay_payment_unique
  on public.subscriptions (provider, provider_subscription_id)
  where provider = 'infinitepay'
    and provider_subscription_id is not null;

-- ---------------------------------------------------------------------------
-- Active subscription helper (used by VIP and Academy)
-- ---------------------------------------------------------------------------

create or replace function public.user_has_active_subscription(
  p_user_id uuid default auth.uid()
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.subscriptions s
    join public.store_members sm on sm.store_id = s.store_id
    where sm.user_id = coalesce(p_user_id, auth.uid())
      and s.status in ('active', 'trialing', 'past_due')
      and s.current_period_end > now()
  );
$$;

revoke execute on function public.user_has_active_subscription(uuid) from public;
revoke execute on function public.user_has_active_subscription(uuid) from anon;
revoke execute on function public.user_has_active_subscription(uuid) from authenticated;
grant execute on function public.user_has_active_subscription(uuid) to service_role;

comment on function public.user_has_active_subscription(uuid) is
  'True when the user belongs to a store with an active paid subscription.';

-- No self-service trial: stores are created by the paid provisioning only.
revoke execute on function public.bootstrap_store(text) from public;
revoke execute on function public.bootstrap_store(text) from anon;
revoke execute on function public.bootstrap_store(text) from authenticated;
grant execute on function public.bootstrap_store(text) to service_role;

-- ---------------------------------------------------------------------------
-- Provision a paid signup without trial (service role / payment webhooks only)
-- ---------------------------------------------------------------------------

create or replace function public.provision_paid_signup(
  p_user_id uuid,
  p_store_name text,
  p_plan_slug text,
  p_provider text,
  p_provider_subscription_id text,
  p_period_end timestamptz
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_plan public.plans;
  v_store public.stores;
  v_slug text;
  v_sub public.subscriptions;
begin
  if p_user_id is null then
    raise exception 'user_id is required';
  end if;
  if coalesce(trim(p_provider_subscription_id), '') = '' then
    raise exception 'provider_subscription_id is required';
  end if;

  select * into v_plan from public.plans where slug = p_plan_slug limit 1;
  if not found then
    raise exception 'plan not found: %', p_plan_slug;
  end if;

  select * into v_sub
  from public.subscriptions s
  where s.provider = p_provider
    and s.provider_subscription_id = p_provider_subscription_id
  limit 1;
  if found then
    return jsonb_build_object(
      'store_id', v_sub.store_id,
      'subscription_id', v_sub.id,
      'plan_id', v_plan.id,
      'plan_slug', v_plan.slug,
      'plan_name', v_plan.name,
      'reused', true
    );
  end if;

  select * into v_store
  from public.stores st
  where st.owner_id = p_user_id
    and st.deleted_at is null
  order by st.created_at asc
  limit 1;

  if not found then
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
  end if;

  update public.subscriptions
  set status = 'canceled', canceled_at = now(), updated_at = now()
  where store_id = v_store.id
    and status in ('active', 'trialing', 'past_due');

  insert into public.subscriptions (
    store_id, plan_id, status, started_at, current_period_end,
    provider, provider_subscription_id
  )
  values (
    v_store.id,
    v_plan.id,
    'active',
    now(),
    coalesce(
      p_period_end,
      now() + make_interval(months => greatest(coalesce(v_plan.cycle_months, 1), 1))
    ),
    p_provider,
    p_provider_subscription_id
  )
  returning * into v_sub;

  update public.stores
  set plan_slug = v_plan.slug, plan_name = v_plan.name, updated_at = now()
  where id = v_store.id;

  return jsonb_build_object(
    'store_id', v_store.id,
    'subscription_id', v_sub.id,
    'plan_id', v_plan.id,
    'plan_slug', v_plan.slug,
    'plan_name', v_plan.name,
    'reused', false
  );
end;
$$;

revoke execute on function public.provision_paid_signup(uuid, text, text, text, text, timestamptz) from public;
revoke execute on function public.provision_paid_signup(uuid, text, text, text, text, timestamptz) from anon;
revoke execute on function public.provision_paid_signup(uuid, text, text, text, text, timestamptz) from authenticated;
grant execute on function public.provision_paid_signup(uuid, text, text, text, text, timestamptz) to service_role;

-- ---------------------------------------------------------------------------
-- VIP suppliers included in every active plan
-- ---------------------------------------------------------------------------

create or replace function public.vip_suppliers_has_access()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_platform_admin()
    or public.user_has_active_subscription(auth.uid())
    or coalesce(
      (select price_cents <= 0 from public.vip_supplier_settings limit 1),
      false
    )
    or exists (
      select 1
      from public.vip_supplier_purchases
      where user_id = auth.uid()
        and status = 'approved'
        and provider = 'mercadopago'
        and environment = 'production'
        and paid_at is not null
    );
$$;

comment on function public.vip_suppliers_has_access() is
  'Lista VIP inclusa para admin, assinantes ativos, modo gratuito ou compras legadas aprovadas.';

-- ---------------------------------------------------------------------------
-- Academy: paid courses require an active plan to access
-- ---------------------------------------------------------------------------

create or replace function public.academy_has_course_access(p_course_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.academy_is_admin()
    or exists (
      select 1
      from public.academy_enrollments e
      join public.academy_courses c on c.id = e.course_id
      where e.course_id = p_course_id
        and e.user_id = auth.uid()
        and e.status in ('active', 'completed')
        and (e.expires_at is null or e.expires_at > now())
        and (
          coalesce(c.is_free, false)
          or coalesce(c.price_cents, 0) <= 0
          or public.user_has_active_subscription(auth.uid())
        )
    );
$$;

create or replace function public.academy_course_detail(p_slug text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_course record;
  v_enrollment record;
  v_enrollment_id uuid;
  v_access boolean := false;
  v_has_active_plan boolean := false;
  v_is_paid_course boolean := false;
  v_is_favorite boolean := false;
  v_modules jsonb := '[]'::jsonb;
  v_reviews jsonb := '[]'::jsonb;
  v_quizzes jsonb := '[]'::jsonb;
  v_certificate jsonb := null;
  v_rating numeric := 0;
  v_rating_count integer := 0;
  v_students integer := 0;
begin
  select
    c.*,
    cat.name as category_name,
    cat.slug as category_slug,
    i.name as instructor_name,
    i.slug as instructor_slug,
    i.avatar_url as instructor_avatar_url,
    i.title as instructor_title,
    i.bio as instructor_bio
  into v_course
  from public.academy_courses c
  left join public.academy_categories cat on cat.id = c.category_id
  left join public.academy_instructors i on i.id = c.instructor_id
  where c.slug = p_slug
    and c.deleted_at is null
    and (
      c.status = 'published'
      or public.academy_manages_course(c.id)
      or public.academy_is_admin()
    )
  limit 1;

  if not found then
    raise exception 'Curso não encontrado';
  end if;

  v_is_paid_course := (not coalesce(v_course.is_free, false))
    and coalesce(v_course.price_cents, 0) > 0;
  v_has_active_plan := public.user_has_active_subscription(auth.uid());

  select * into v_enrollment
  from public.academy_enrollments
  where user_id = auth.uid()
    and course_id = v_course.id
    and status in ('active', 'completed')
    and (expires_at is null or expires_at > now())
  order by created_at desc
  limit 1;

  if found then
    v_enrollment_id := v_enrollment.id;
  end if;

  v_access := (
      v_enrollment_id is not null
      and (not v_is_paid_course or v_has_active_plan)
    )
    or public.academy_manages_course(v_course.id)
    or public.academy_is_admin();

  select exists (
    select 1 from public.academy_favorites
    where course_id = v_course.id and user_id = auth.uid()
  ) into v_is_favorite;

  select coalesce(round(avg(r.rating)::numeric, 1), 0), count(*)::int
  into v_rating, v_rating_count
  from public.academy_reviews r
  where r.course_id = v_course.id and r.status = 'published';

  select count(*)::int into v_students
  from public.academy_enrollments e
  where e.course_id = v_course.id and e.status in ('active', 'completed');

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', m.id,
    'course_id', m.course_id,
    'title', m.title,
    'description', m.description,
    'sort_order', m.sort_order,
    'lessons', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', l.id,
        'module_id', l.module_id,
        'course_id', l.course_id,
        'title', l.title,
        'description', l.description,
        'sort_order', l.sort_order,
        'duration_seconds', l.duration_seconds,
        'is_free_preview', l.is_free_preview,
        'is_published', l.is_published,
        'is_locked', not (v_access or l.is_free_preview),
        'progress', case when lp.id is null then null else jsonb_build_object(
          'position_seconds', lp.position_seconds,
          'watched_seconds', lp.watched_seconds,
          'completed', lp.completed
        ) end,
        'materials', case when (v_access or l.is_free_preview) then coalesce((
          select jsonb_agg(jsonb_build_object(
            'id', mat.id,
            'lesson_id', mat.lesson_id,
            'title', mat.title,
            'description', mat.description,
            'kind', mat.kind,
            'url', mat.url,
            'requires_signed_url', mat.storage_path is not null,
            'sort_order', mat.sort_order
          ) order by mat.sort_order)
          from public.academy_lesson_materials mat
          where mat.lesson_id = l.id
        ), '[]'::jsonb) else '[]'::jsonb end,
        'video', case when (v_access or l.is_free_preview) then (
          select jsonb_build_object(
            'status', va.status,
            'duration_seconds', va.duration_seconds,
            'thumbnail_url', va.thumbnail_url,
            'has_video', va.status = 'ready'
          )
          from public.academy_video_assets va
          where va.lesson_id = l.id and va.status <> 'deleted'
          order by va.updated_at desc
          limit 1
        ) else null end,
        'quiz_id', case when (v_access or l.is_free_preview) then (
          select q.id from public.academy_quizzes q
          where q.lesson_id = l.id and q.active
          order by q.sort_order
          limit 1
        ) else null end
      ) order by l.sort_order)
      from public.academy_lessons l
      left join public.academy_lesson_progress lp
        on lp.lesson_id = l.id
       and lp.enrollment_id = v_enrollment_id
      where l.module_id = m.id and l.is_published
    ), '[]'::jsonb)
  ) order by m.sort_order), '[]'::jsonb)
  into v_modules
  from public.academy_modules m
  where m.course_id = v_course.id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', r.id,
    'course_id', r.course_id,
    'user_id', r.user_id,
    'rating', r.rating,
    'comment', r.comment,
    'created_at', r.created_at,
    'user_name', coalesce(p.name, 'Aluno'),
    'avatar_url', p.avatar_url
  ) order by r.created_at desc), '[]'::jsonb)
  into v_reviews
  from (
    select * from public.academy_reviews
    where course_id = v_course.id and status = 'published'
    order by created_at desc
    limit 30
  ) r
  left join public.profiles p on p.user_id = r.user_id;

  if v_access then
    select coalesce(jsonb_agg(jsonb_build_object(
      'id', q.id,
      'course_id', q.course_id,
      'lesson_id', q.lesson_id,
      'title', q.title,
      'description', q.description,
      'passing_score', q.passing_score,
      'max_attempts', q.max_attempts,
      'sort_order', q.sort_order
    ) order by q.sort_order), '[]'::jsonb)
    into v_quizzes
    from public.academy_quizzes q
    where q.course_id = v_course.id and q.active;

    select jsonb_build_object(
      'id', cert.id,
      'code', cert.code,
      'student_name', cert.student_name,
      'course_title', cert.course_title,
      'workload_minutes', cert.workload_minutes,
      'issued_at', cert.issued_at
    )
    into v_certificate
    from public.academy_certificates cert
    where cert.enrollment_id = v_enrollment_id and cert.revoked_at is null
    limit 1;
  end if;

  return jsonb_build_object(
    'course', jsonb_build_object(
      'id', v_course.id,
      'category_id', v_course.category_id,
      'category_name', v_course.category_name,
      'category_slug', v_course.category_slug,
      'instructor_id', v_course.instructor_id,
      'instructor_name', coalesce(v_course.instructor_name, 'HALMEX Academy'),
      'instructor_avatar_url', v_course.instructor_avatar_url,
      'instructor_title', v_course.instructor_title,
      'instructor_bio', v_course.instructor_bio,
      'instructor_slug', v_course.instructor_slug,
      'title', v_course.title,
      'slug', v_course.slug,
      'subtitle', v_course.subtitle,
      'description', v_course.description,
      'cover_url', v_course.cover_url,
      'level', v_course.level,
      'language', v_course.language,
      'price_cents', v_course.price_cents,
      'is_free', v_course.is_free,
      'status', v_course.status,
      'featured', v_course.featured,
      'workload_minutes', v_course.workload_minutes,
      'certificate_enabled', v_course.certificate_enabled,
      'lessons_count', (
        select count(*)::int from public.academy_lessons l
        where l.course_id = v_course.id and l.is_published
      ),
      'modules_count', (
        select count(*)::int from public.academy_modules m
        where m.course_id = v_course.id
      ),
      'duration_seconds', (
        select coalesce(sum(l.duration_seconds), 0)::int from public.academy_lessons l
        where l.course_id = v_course.id and l.is_published
      ),
      'students_count', v_students,
      'rating_average', v_rating,
      'rating_count', v_rating_count,
      'is_enrolled', v_enrollment_id is not null,
      'is_favorite', v_is_favorite,
      'published_at', v_course.published_at,
      'created_at', v_course.created_at
    ),
    'instructor', case when v_course.instructor_id is null then null else jsonb_build_object(
      'id', v_course.instructor_id,
      'name', v_course.instructor_name,
      'slug', v_course.instructor_slug,
      'title', v_course.instructor_title,
      'bio', v_course.instructor_bio,
      'avatar_url', v_course.instructor_avatar_url
    ) end,
    'category', case when v_course.category_id is null then null else jsonb_build_object(
      'id', v_course.category_id,
      'name', v_course.category_name,
      'slug', v_course.category_slug
    ) end,
    'modules', v_modules,
    'reviews', v_reviews,
    'quizzes', v_quizzes,
    'enrollment', case when v_enrollment_id is null then null else jsonb_build_object(
      'id', v_enrollment_id,
      'status', v_enrollment.status,
      'source', v_enrollment.source,
      'progress_percent', v_enrollment.progress_percent,
      'last_lesson_id', v_enrollment.last_lesson_id,
      'enrolled_at', v_enrollment.enrolled_at,
      'completed_at', v_enrollment.completed_at
    ) end,
    'certificate', v_certificate,
    'has_active_plan', v_has_active_plan,
    'has_access', v_access
  );
end;
$$;
