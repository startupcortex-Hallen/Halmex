-- Academy: RPCs sanitizadas para catálogo, detalhes, progresso e certificados.

-- ---------------------------------------------------------------------------
-- Catálogo
-- ---------------------------------------------------------------------------

create or replace function public.academy_catalog(
  p_search text default null,
  p_category text default null,
  p_price text default 'all',
  p_level text default 'all',
  p_featured boolean default null,
  p_limit integer default 60,
  p_offset integer default 0
)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  with filtered as (
    select
      c.*,
      cat.name as category_name,
      cat.slug as category_slug,
      i.name as instructor_name,
      i.avatar_url as instructor_avatar_url,
      (select count(*)::int from public.academy_lessons l
        where l.course_id = c.id and l.is_published) as lessons_count,
      (select count(*)::int from public.academy_modules m
        where m.course_id = c.id) as modules_count,
      (select coalesce(sum(l.duration_seconds), 0)::int from public.academy_lessons l
        where l.course_id = c.id and l.is_published) as duration_seconds,
      (select count(*)::int from public.academy_enrollments e
        where e.course_id = c.id and e.status in ('active', 'completed')) as students_count,
      (select coalesce(round(avg(r.rating)::numeric, 1), 0)::float8 from public.academy_reviews r
        where r.course_id = c.id and r.status = 'published') as rating_average,
      (select count(*)::int from public.academy_reviews r
        where r.course_id = c.id and r.status = 'published') as rating_count,
      exists (
        select 1 from public.academy_enrollments e
        where e.course_id = c.id and e.user_id = auth.uid()
          and e.status in ('active', 'completed')
      ) as is_enrolled,
      exists (
        select 1 from public.academy_favorites f
        where f.course_id = c.id and f.user_id = auth.uid()
      ) as is_favorite
    from public.academy_courses c
    left join public.academy_categories cat on cat.id = c.category_id
    left join public.academy_instructors i on i.id = c.instructor_id
    where c.status = 'published'
      and c.deleted_at is null
      and (
        p_search is null or trim(p_search) = ''
        or c.title ilike '%' || trim(p_search) || '%'
        or c.subtitle ilike '%' || trim(p_search) || '%'
        or c.description ilike '%' || trim(p_search) || '%'
        or coalesce(i.name, '') ilike '%' || trim(p_search) || '%'
      )
      and (p_category is null or trim(p_category) = '' or cat.slug = p_category)
      and (
        p_price is null or p_price = 'all'
        or (p_price = 'free' and (c.is_free or c.price_cents = 0))
        or (p_price = 'paid' and not c.is_free and c.price_cents > 0)
      )
      and (p_level is null or p_level = 'all' or c.level = p_level)
      and (p_featured is null or c.featured = p_featured)
  ),
  cards as (
    select
      f.featured,
      f.published_at,
      f.created_at,
      jsonb_build_object(
        'id', f.id,
        'category_id', f.category_id,
        'category_name', f.category_name,
        'category_slug', f.category_slug,
        'instructor_id', f.instructor_id,
        'instructor_name', coalesce(f.instructor_name, 'HALMEX Academy'),
        'instructor_avatar_url', f.instructor_avatar_url,
        'title', f.title,
        'slug', f.slug,
        'subtitle', f.subtitle,
        'description', f.description,
        'cover_url', f.cover_url,
        'level', f.level,
        'language', f.language,
        'price_cents', f.price_cents,
        'is_free', f.is_free,
        'status', f.status,
        'featured', f.featured,
        'workload_minutes', f.workload_minutes,
        'certificate_enabled', f.certificate_enabled,
        'lessons_count', f.lessons_count,
        'modules_count', f.modules_count,
        'duration_seconds', f.duration_seconds,
        'students_count', f.students_count,
        'rating_average', f.rating_average,
        'rating_count', f.rating_count,
        'is_enrolled', f.is_enrolled,
        'is_favorite', f.is_favorite,
        'published_at', f.published_at,
        'created_at', f.created_at
      ) as card
    from filtered f
  )
  select jsonb_build_object(
    'total', (select count(*) from filtered),
    'courses', coalesce((
      select jsonb_agg(s.card order by s.featured desc, s.published_at desc nulls last, s.created_at desc)
      from (
        select card, featured, published_at, created_at
        from cards
        order by featured desc, published_at desc nulls last, created_at desc
        limit least(greatest(p_limit, 0), 120)
        offset greatest(p_offset, 0)
      ) s
    ), '[]'::jsonb)
  );
$$;

-- ---------------------------------------------------------------------------
-- Detalhe do curso
-- ---------------------------------------------------------------------------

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

  v_access := v_enrollment_id is not null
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
    'has_access', v_access
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Área do aluno
-- ---------------------------------------------------------------------------

create or replace function public.academy_my_courses()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', e.id,
    'user_id', e.user_id,
    'course_id', e.course_id,
    'status', e.status,
    'source', e.source,
    'progress_percent', e.progress_percent,
    'last_lesson_id', e.last_lesson_id,
    'enrolled_at', e.enrolled_at,
    'completed_at', e.completed_at,
    'updated_at', e.updated_at,
    'next_lesson_id', (
      select l.id
      from public.academy_lessons l
      where l.course_id = c.id
        and l.is_published
        and not exists (
          select 1 from public.academy_lesson_progress lp
          where lp.enrollment_id = e.id and lp.lesson_id = l.id and lp.completed
        )
      order by l.sort_order, l.created_at
      limit 1
    ),
    'certificate', (
      select jsonb_build_object(
        'id', cert.id,
        'code', cert.code,
        'course_id', cert.course_id,
        'course_title', cert.course_title,
        'student_name', cert.student_name,
        'workload_minutes', cert.workload_minutes,
        'issued_at', cert.issued_at,
        'revoked_at', cert.revoked_at
      )
      from public.academy_certificates cert
      where cert.enrollment_id = e.id and cert.revoked_at is null
      limit 1
    ),
    'course', jsonb_build_object(
      'id', c.id,
      'category_id', c.category_id,
      'category_name', cat.name,
      'category_slug', cat.slug,
      'instructor_id', c.instructor_id,
      'instructor_name', coalesce(i.name, 'HALMEX Academy'),
      'instructor_avatar_url', i.avatar_url,
      'title', c.title,
      'slug', c.slug,
      'subtitle', c.subtitle,
      'description', c.description,
      'cover_url', c.cover_url,
      'level', c.level,
      'language', c.language,
      'price_cents', c.price_cents,
      'is_free', c.is_free,
      'status', c.status,
      'featured', c.featured,
      'workload_minutes', c.workload_minutes,
      'certificate_enabled', c.certificate_enabled,
      'lessons_count', (
        select count(*)::int from public.academy_lessons l
        where l.course_id = c.id and l.is_published
      ),
      'modules_count', (
        select count(*)::int from public.academy_modules m where m.course_id = c.id
      ),
      'duration_seconds', (
        select coalesce(sum(l.duration_seconds), 0)::int from public.academy_lessons l
        where l.course_id = c.id and l.is_published
      ),
      'students_count', (
        select count(*)::int from public.academy_enrollments e2
        where e2.course_id = c.id and e2.status in ('active', 'completed')
      ),
      'rating_average', (
        select coalesce(round(avg(r.rating)::numeric, 1), 0)::float8
        from public.academy_reviews r
        where r.course_id = c.id and r.status = 'published'
      ),
      'rating_count', (
        select count(*)::int from public.academy_reviews r
        where r.course_id = c.id and r.status = 'published'
      ),
      'is_enrolled', true,
      'is_favorite', exists (
        select 1 from public.academy_favorites f
        where f.course_id = c.id and f.user_id = auth.uid()
      ),
      'published_at', c.published_at,
      'created_at', c.created_at
    )
  ) order by e.updated_at desc), '[]'::jsonb)
  from public.academy_enrollments e
  join public.academy_courses c on c.id = e.course_id
  left join public.academy_categories cat on cat.id = c.category_id
  left join public.academy_instructors i on i.id = c.instructor_id
  where e.user_id = auth.uid()
    and e.status in ('active', 'completed')
    and c.deleted_at is null;
$$;

create or replace function public.academy_my_certificates()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', cert.id,
    'code', cert.code,
    'enrollment_id', cert.enrollment_id,
    'course_id', cert.course_id,
    'course_title', cert.course_title,
    'course_slug', c.slug,
    'course_cover_url', c.cover_url,
    'student_name', cert.student_name,
    'workload_minutes', cert.workload_minutes,
    'issued_at', cert.issued_at,
    'revoked_at', cert.revoked_at
  ) order by cert.issued_at desc), '[]'::jsonb)
  from public.academy_certificates cert
  left join public.academy_courses c on c.id = cert.course_id
  where cert.user_id = auth.uid() and cert.revoked_at is null;
$$;

create or replace function public.academy_verify_certificate(p_code text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_cert record;
begin
  select id, code, student_name, course_title, workload_minutes, issued_at, revoked_at
  into v_cert
  from public.academy_certificates
  where upper(code) = upper(trim(coalesce(p_code, '')))
  limit 1;

  if not found then
    return jsonb_build_object('valid', false);
  end if;

  return jsonb_build_object(
    'valid', v_cert.revoked_at is null,
    'code', v_cert.code,
    'student_name', case when v_cert.revoked_at is null then v_cert.student_name else null end,
    'course_title', case when v_cert.revoked_at is null then v_cert.course_title else null end,
    'workload_minutes', case when v_cert.revoked_at is null then v_cert.workload_minutes else null end,
    'issued_at', v_cert.issued_at,
    'revoked_at', v_cert.revoked_at
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Progresso
-- ---------------------------------------------------------------------------

create or replace function public.academy_record_progress(
  p_lesson_id uuid,
  p_position_seconds integer default 0,
  p_watched_seconds integer default 0,
  p_completed boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_course_id uuid;
  v_enrollment_id uuid;
  v_total integer := 0;
  v_done integer := 0;
  v_progress numeric(5, 2) := 0;
begin
  if auth.uid() is null then
    raise exception 'Unauthorized';
  end if;

  select l.course_id into v_course_id
  from public.academy_lessons l
  join public.academy_courses c on c.id = l.course_id
  where l.id = p_lesson_id
    and l.is_published
    and c.status = 'published'
    and c.deleted_at is null;

  if v_course_id is null then
    raise exception 'Aula não encontrada';
  end if;

  select id into v_enrollment_id
  from public.academy_enrollments
  where user_id = auth.uid()
    and course_id = v_course_id
    and status in ('active', 'completed')
    and (expires_at is null or expires_at > now())
  order by created_at desc
  limit 1;

  if v_enrollment_id is null then
    raise exception 'Matrícula necessária';
  end if;

  insert into public.academy_lesson_progress (
    enrollment_id, lesson_id, user_id, position_seconds, watched_seconds, completed, completed_at
  )
  values (
    v_enrollment_id,
    p_lesson_id,
    auth.uid(),
    greatest(coalesce(p_position_seconds, 0), 0),
    greatest(coalesce(p_watched_seconds, 0), 0),
    coalesce(p_completed, false),
    case when coalesce(p_completed, false) then now() else null end
  )
  on conflict (enrollment_id, lesson_id) do update set
    position_seconds = excluded.position_seconds,
    watched_seconds = greatest(public.academy_lesson_progress.watched_seconds, excluded.watched_seconds),
    completed = public.academy_lesson_progress.completed or excluded.completed,
    completed_at = coalesce(public.academy_lesson_progress.completed_at, excluded.completed_at),
    updated_at = now();

  select count(*)::int into v_total
  from public.academy_lessons
  where course_id = v_course_id and is_published;

  select count(*)::int into v_done
  from public.academy_lesson_progress lp
  join public.academy_lessons l on l.id = lp.lesson_id
  where lp.enrollment_id = v_enrollment_id
    and lp.completed
    and l.is_published;

  v_progress := case when v_total = 0 then 0
    else round((v_done::numeric * 100.0) / v_total, 2) end;

  update public.academy_enrollments
  set
    progress_percent = v_progress,
    last_lesson_id = p_lesson_id,
    status = case when v_progress >= 100 then 'completed' else 'active' end,
    completed_at = case when v_progress >= 100 then coalesce(completed_at, now()) else completed_at end,
    updated_at = now()
  where id = v_enrollment_id;

  return jsonb_build_object(
    'progress_percent', v_progress,
    'completed', v_progress >= 100,
    'lessons_completed', v_done,
    'lessons_total', v_total
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Favoritos e questionários
-- ---------------------------------------------------------------------------

create or replace function public.academy_toggle_favorite(p_course_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Unauthorized';
  end if;

  if exists (
    select 1 from public.academy_favorites
    where user_id = auth.uid() and course_id = p_course_id
  ) then
    delete from public.academy_favorites
    where user_id = auth.uid() and course_id = p_course_id;
    return false;
  end if;

  insert into public.academy_favorites (user_id, course_id)
  values (auth.uid(), p_course_id)
  on conflict do nothing;
  return true;
end;
$$;

create or replace function public.academy_quiz(p_quiz_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_quiz record;
  v_access boolean;
  v_questions jsonb;
begin
  select * into v_quiz
  from public.academy_quizzes
  where id = p_quiz_id and active;

  if not found then
    raise exception 'Questionário não encontrado';
  end if;

  v_access := public.academy_has_course_access(v_quiz.course_id)
    or public.academy_manages_course(v_quiz.course_id)
    or public.academy_is_admin();

  if not v_access then
    raise exception 'Acesso negado';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', q.id,
    'quiz_id', q.quiz_id,
    'prompt', q.prompt,
    'points', q.points,
    'sort_order', q.sort_order,
    'options', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', o.id,
        'label', o.label,
        'sort_order', o.sort_order
      ) order by o.sort_order)
      from public.academy_quiz_options o
      where o.question_id = q.id
    ), '[]'::jsonb)
  ) order by q.sort_order), '[]'::jsonb)
  into v_questions
  from public.academy_quiz_questions q
  where q.quiz_id = v_quiz.id;

  return jsonb_build_object(
    'id', v_quiz.id,
    'course_id', v_quiz.course_id,
    'lesson_id', v_quiz.lesson_id,
    'title', v_quiz.title,
    'description', v_quiz.description,
    'passing_score', v_quiz.passing_score,
    'max_attempts', v_quiz.max_attempts,
    'questions', v_questions
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Permissões
-- ---------------------------------------------------------------------------

revoke execute on function public.academy_catalog(text, text, text, text, boolean, integer, integer) from public;
revoke execute on function public.academy_course_detail(text) from public;
revoke execute on function public.academy_my_courses() from public;
revoke execute on function public.academy_my_certificates() from public;
revoke execute on function public.academy_verify_certificate(text) from public;
revoke execute on function public.academy_record_progress(uuid, integer, integer, boolean) from public;
revoke execute on function public.academy_toggle_favorite(uuid) from public;
revoke execute on function public.academy_quiz(uuid) from public;

grant execute on function public.academy_catalog(text, text, text, text, boolean, integer, integer) to anon, authenticated;
grant execute on function public.academy_course_detail(text) to anon, authenticated;
grant execute on function public.academy_verify_certificate(text) to anon, authenticated;
grant execute on function public.academy_my_courses() to authenticated;
grant execute on function public.academy_my_certificates() to authenticated;
grant execute on function public.academy_record_progress(uuid, integer, integer, boolean) to authenticated;
grant execute on function public.academy_toggle_favorite(uuid) to authenticated;
grant execute on function public.academy_quiz(uuid) to authenticated;

