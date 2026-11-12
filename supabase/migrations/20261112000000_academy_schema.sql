-- Academy: cursos, aulas, vídeos, matrículas, quizzes e certificados.
-- Estrutura independente do app de gestão, reutilizando profiles/auth como
-- identidade do aluno, instrutor e administrador.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- Catálogo
-- ---------------------------------------------------------------------------

create table if not exists public.academy_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  description text not null default '',
  icon text,
  sort_order integer not null default 0,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.academy_instructors (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  name text not null,
  slug text not null unique,
  title text not null default '',
  bio text not null default '',
  avatar_url text,
  email text,
  active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.academy_courses (
  id uuid primary key default gen_random_uuid(),
  category_id uuid references public.academy_categories(id) on delete set null,
  instructor_id uuid references public.academy_instructors(id) on delete set null,
  created_by uuid references auth.users(id) on delete set null,
  title text not null,
  slug text not null unique,
  subtitle text not null default '',
  description text not null default '',
  cover_url text,
  level text not null default 'beginner'
    check (level in ('beginner', 'intermediate', 'advanced')),
  language text not null default 'pt-BR',
  price_cents integer not null default 0 check (price_cents >= 0),
  is_free boolean not null default false,
  status text not null default 'draft'
    check (status in ('draft', 'published', 'archived')),
  featured boolean not null default false,
  workload_minutes integer not null default 0 check (workload_minutes >= 0),
  certificate_enabled boolean not null default true,
  published_at timestamptz,
  archived_at timestamptz,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.academy_modules (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.academy_courses(id) on delete cascade,
  title text not null,
  description text not null default '',
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.academy_lessons (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.academy_modules(id) on delete cascade,
  course_id uuid not null references public.academy_courses(id) on delete cascade,
  title text not null,
  description text not null default '',
  sort_order integer not null default 0,
  duration_seconds integer not null default 0 check (duration_seconds >= 0),
  is_free_preview boolean not null default false,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.academy_lesson_materials (
  id uuid primary key default gen_random_uuid(),
  lesson_id uuid not null references public.academy_lessons(id) on delete cascade,
  title text not null,
  description text not null default '',
  kind text not null default 'link'
    check (kind in ('pdf', 'link', 'file', 'video', 'other')),
  url text,
  storage_path text,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.academy_video_assets (
  id uuid primary key default gen_random_uuid(),
  course_id uuid references public.academy_courses(id) on delete cascade,
  lesson_id uuid references public.academy_lessons(id) on delete cascade,
  provider text not null default 'kinescope'
    check (provider in ('kinescope', 'bunny', 'mux', 'panda', 'external')),
  provider_video_id text not null,
  playback_id text,
  status text not null default 'pending'
    check (status in ('pending', 'uploading', 'processing', 'ready', 'failed', 'deleted')),
  thumbnail_url text,
  duration_seconds integer not null default 0,
  error_message text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (provider, provider_video_id)
);

-- ---------------------------------------------------------------------------
-- Comercial / matrículas
-- ---------------------------------------------------------------------------

create table if not exists public.academy_orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  course_id uuid references public.academy_courses(id) on delete set null,
  amount_cents integer not null default 0 check (amount_cents >= 0),
  currency text not null default 'BRL',
  status text not null default 'pending'
    check (status in ('pending', 'paid', 'failed', 'refunded', 'canceled')),
  payment_mode text not null default 'simulation',
  provider text not null default 'simulation',
  provider_order_id text,
  checkout_payload jsonb not null default '{}'::jsonb,
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.academy_enrollments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  course_id uuid not null references public.academy_courses(id) on delete cascade,
  order_id uuid references public.academy_orders(id) on delete set null,
  status text not null default 'active'
    check (status in ('active', 'completed', 'canceled', 'expired')),
  source text not null default 'purchase'
    check (source in ('free', 'purchase', 'admin', 'demo')),
  enrolled_at timestamptz not null default now(),
  expires_at timestamptz,
  completed_at timestamptz,
  progress_percent numeric(5, 2) not null default 0
    check (progress_percent >= 0 and progress_percent <= 100),
  last_lesson_id uuid references public.academy_lessons(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, course_id)
);

create table if not exists public.academy_lesson_progress (
  id uuid primary key default gen_random_uuid(),
  enrollment_id uuid not null references public.academy_enrollments(id) on delete cascade,
  lesson_id uuid not null references public.academy_lessons(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  position_seconds integer not null default 0 check (position_seconds >= 0),
  watched_seconds integer not null default 0 check (watched_seconds >= 0),
  completed boolean not null default false,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (enrollment_id, lesson_id)
);

create table if not exists public.academy_reviews (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.academy_courses(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  enrollment_id uuid references public.academy_enrollments(id) on delete set null,
  rating integer not null check (rating between 1 and 5),
  comment text not null default '',
  status text not null default 'published'
    check (status in ('pending', 'published', 'hidden')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (course_id, user_id)
);

create table if not exists public.academy_favorites (
  user_id uuid not null references auth.users(id) on delete cascade,
  course_id uuid not null references public.academy_courses(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, course_id)
);

-- ---------------------------------------------------------------------------
-- Questionários
-- ---------------------------------------------------------------------------

create table if not exists public.academy_quizzes (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.academy_courses(id) on delete cascade,
  module_id uuid references public.academy_modules(id) on delete set null,
  lesson_id uuid references public.academy_lessons(id) on delete set null,
  title text not null,
  description text not null default '',
  passing_score integer not null default 70 check (passing_score between 0 and 100),
  max_attempts integer not null default 0 check (max_attempts >= 0),
  active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.academy_quiz_questions (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.academy_quizzes(id) on delete cascade,
  prompt text not null,
  explanation text not null default '',
  points integer not null default 1 check (points > 0),
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.academy_quiz_options (
  id uuid primary key default gen_random_uuid(),
  question_id uuid not null references public.academy_quiz_questions(id) on delete cascade,
  label text not null,
  is_correct boolean not null default false,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.academy_quiz_attempts (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.academy_quizzes(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  enrollment_id uuid references public.academy_enrollments(id) on delete set null,
  answers jsonb not null default '{}'::jsonb,
  score numeric(5, 2) not null default 0,
  passed boolean not null default false,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Certificados / auditoria
-- ---------------------------------------------------------------------------

create table if not exists public.academy_certificates (
  id uuid primary key default gen_random_uuid(),
  enrollment_id uuid not null unique references public.academy_enrollments(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  course_id uuid references public.academy_courses(id) on delete set null,
  code text not null unique,
  student_name text not null,
  course_title text not null,
  workload_minutes integer not null default 0,
  issued_at timestamptz not null default now(),
  revoked_at timestamptz,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.academy_audit_logs (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references auth.users(id) on delete set null,
  action text not null,
  entity text not null,
  entity_id text,
  before jsonb,
  after jsonb,
  ip text,
  user_agent text,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Índices
-- ---------------------------------------------------------------------------

create index if not exists idx_academy_categories_slug on public.academy_categories (slug);
create index if not exists idx_academy_instructors_slug on public.academy_instructors (slug);
create index if not exists idx_academy_courses_status on public.academy_courses (status, deleted_at);
create index if not exists idx_academy_courses_category on public.academy_courses (category_id);
create index if not exists idx_academy_courses_instructor on public.academy_courses (instructor_id);
create index if not exists idx_academy_courses_featured on public.academy_courses (featured, status);
create index if not exists idx_academy_courses_title on public.academy_courses (lower(title));
create index if not exists idx_academy_modules_course on public.academy_modules (course_id, sort_order);
create index if not exists idx_academy_lessons_module on public.academy_lessons (module_id, sort_order);
create index if not exists idx_academy_lessons_course on public.academy_lessons (course_id, sort_order);
create index if not exists idx_academy_materials_lesson on public.academy_lesson_materials (lesson_id, sort_order);
create unique index if not exists ux_academy_video_lesson_active
  on public.academy_video_assets (lesson_id)
  where lesson_id is not null and status <> 'deleted';
create index if not exists idx_academy_video_status on public.academy_video_assets (status);
create index if not exists idx_academy_orders_user on public.academy_orders (user_id, created_at desc);
create index if not exists idx_academy_orders_course on public.academy_orders (course_id, status);
create index if not exists idx_academy_enrollments_user on public.academy_enrollments (user_id, updated_at desc);
create index if not exists idx_academy_enrollments_course on public.academy_enrollments (course_id, status);
create index if not exists idx_academy_progress_enrollment on public.academy_lesson_progress (enrollment_id);
create index if not exists idx_academy_progress_user on public.academy_lesson_progress (user_id, updated_at desc);
create index if not exists idx_academy_reviews_course on public.academy_reviews (course_id, status, created_at desc);
create index if not exists idx_academy_favorites_user on public.academy_favorites (user_id, created_at desc);
create index if not exists idx_academy_quizzes_course on public.academy_quizzes (course_id, active);
create index if not exists idx_academy_questions_quiz on public.academy_quiz_questions (quiz_id, sort_order);
create index if not exists idx_academy_options_question on public.academy_quiz_options (question_id, sort_order);
create index if not exists idx_academy_attempts_user on public.academy_quiz_attempts (user_id, quiz_id);
create index if not exists idx_academy_certificates_user on public.academy_certificates (user_id, issued_at desc);
create index if not exists idx_academy_certificates_code on public.academy_certificates (upper(code));
create index if not exists idx_academy_audit_created on public.academy_audit_logs (created_at desc);

-- ---------------------------------------------------------------------------
-- updated_at
-- ---------------------------------------------------------------------------

drop trigger if exists set_updated_at on public.academy_categories;
create trigger set_updated_at before update on public.academy_categories
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.academy_instructors;
create trigger set_updated_at before update on public.academy_instructors
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.academy_courses;
create trigger set_updated_at before update on public.academy_courses
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.academy_modules;
create trigger set_updated_at before update on public.academy_modules
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.academy_lessons;
create trigger set_updated_at before update on public.academy_lessons
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.academy_video_assets;
create trigger set_updated_at before update on public.academy_video_assets
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.academy_orders;
create trigger set_updated_at before update on public.academy_orders
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.academy_enrollments;
create trigger set_updated_at before update on public.academy_enrollments
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.academy_lesson_progress;
create trigger set_updated_at before update on public.academy_lesson_progress
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.academy_reviews;
create trigger set_updated_at before update on public.academy_reviews
  for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.academy_quizzes;
create trigger set_updated_at before update on public.academy_quizzes
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Helpers de autorização
-- ---------------------------------------------------------------------------

create or replace function public.academy_is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (select is_platform_admin from public.profiles where user_id = auth.uid()),
    false
  );
$$;

create or replace function public.academy_manages_course(p_course_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.academy_is_admin()
    or exists (
      select 1
      from public.academy_courses c
      left join public.academy_instructors i on i.id = c.instructor_id
      where c.id = p_course_id
        and (c.created_by = auth.uid() or i.user_id = auth.uid())
    );
$$;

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
      where e.course_id = p_course_id
        and e.user_id = auth.uid()
        and e.status in ('active', 'completed')
        and (e.expires_at is null or e.expires_at > now())
    );
$$;

create or replace function public.academy_course_for_lesson(p_lesson_id uuid)
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select course_id from public.academy_lessons where id = p_lesson_id;
$$;

create or replace function public.academy_enrollment_for_course(p_course_id uuid)
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select id
  from public.academy_enrollments
  where user_id = auth.uid()
    and course_id = p_course_id
    and status in ('active', 'completed')
    and (expires_at is null or expires_at > now())
  order by created_at desc
  limit 1;
$$;

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------

alter table public.academy_categories enable row level security;
alter table public.academy_instructors enable row level security;
alter table public.academy_courses enable row level security;
alter table public.academy_modules enable row level security;
alter table public.academy_lessons enable row level security;
alter table public.academy_lesson_materials enable row level security;
alter table public.academy_video_assets enable row level security;
alter table public.academy_orders enable row level security;
alter table public.academy_enrollments enable row level security;
alter table public.academy_lesson_progress enable row level security;
alter table public.academy_reviews enable row level security;
alter table public.academy_favorites enable row level security;
alter table public.academy_quizzes enable row level security;
alter table public.academy_quiz_questions enable row level security;
alter table public.academy_quiz_options enable row level security;
alter table public.academy_quiz_attempts enable row level security;
alter table public.academy_certificates enable row level security;
alter table public.academy_audit_logs enable row level security;

-- Categorias
drop policy if exists academy_categories_select on public.academy_categories;
create policy academy_categories_select on public.academy_categories
  for select using (active or public.academy_is_admin());
drop policy if exists academy_categories_write on public.academy_categories;
create policy academy_categories_write on public.academy_categories
  for all using (public.academy_is_admin())
  with check (public.academy_is_admin());

-- Instrutores
drop policy if exists academy_instructors_select on public.academy_instructors;
create policy academy_instructors_select on public.academy_instructors
  for select using (active or user_id = auth.uid() or public.academy_is_admin());
drop policy if exists academy_instructors_insert on public.academy_instructors;
create policy academy_instructors_insert on public.academy_instructors
  for insert with check (public.academy_is_admin());
drop policy if exists academy_instructors_update on public.academy_instructors;
create policy academy_instructors_update on public.academy_instructors
  for update using (user_id = auth.uid() or public.academy_is_admin())
  with check (user_id = auth.uid() or public.academy_is_admin());
drop policy if exists academy_instructors_delete on public.academy_instructors;
create policy academy_instructors_delete on public.academy_instructors
  for delete using (public.academy_is_admin());

-- Cursos
drop policy if exists academy_courses_select on public.academy_courses;
create policy academy_courses_select on public.academy_courses
  for select using (
    (status = 'published' and deleted_at is null)
    or public.academy_manages_course(id)
    or public.academy_is_admin()
  );
drop policy if exists academy_courses_insert on public.academy_courses;
create policy academy_courses_insert on public.academy_courses
  for insert with check (public.academy_is_admin());
drop policy if exists academy_courses_update on public.academy_courses;
create policy academy_courses_update on public.academy_courses
  for update using (public.academy_is_admin() or public.academy_manages_course(id))
  with check (public.academy_is_admin() or public.academy_manages_course(id));
drop policy if exists academy_courses_delete on public.academy_courses;
create policy academy_courses_delete on public.academy_courses
  for delete using (public.academy_is_admin());

-- Módulos / aulas / materiais: leitura e escrita apenas para gestores.
-- O aluno recebe o currículo sanitizado pelas RPCs.
drop policy if exists academy_modules_select on public.academy_modules;
create policy academy_modules_select on public.academy_modules
  for select using (public.academy_manages_course(course_id));
drop policy if exists academy_modules_write on public.academy_modules;
create policy academy_modules_write on public.academy_modules
  for all using (public.academy_manages_course(course_id))
  with check (public.academy_manages_course(course_id));

drop policy if exists academy_lessons_select on public.academy_lessons;
create policy academy_lessons_select on public.academy_lessons
  for select using (public.academy_manages_course(course_id));
drop policy if exists academy_lessons_write on public.academy_lessons;
create policy academy_lessons_write on public.academy_lessons
  for all using (public.academy_manages_course(course_id))
  with check (public.academy_manages_course(course_id));

drop policy if exists academy_materials_select on public.academy_lesson_materials;
create policy academy_materials_select on public.academy_lesson_materials
  for select using (
    exists (
      select 1 from public.academy_lessons l
      where l.id = lesson_id and public.academy_manages_course(l.course_id)
    )
  );
drop policy if exists academy_materials_write on public.academy_lesson_materials;
create policy academy_materials_write on public.academy_lesson_materials
  for all using (
    exists (
      select 1 from public.academy_lessons l
      where l.id = lesson_id and public.academy_manages_course(l.course_id)
    )
  )
  with check (
    exists (
      select 1 from public.academy_lessons l
      where l.id = lesson_id and public.academy_manages_course(l.course_id)
    )
  );

-- Vídeos: metadados e chaves nunca são lidos pelo aluno diretamente.
drop policy if exists academy_video_assets_select on public.academy_video_assets;
create policy academy_video_assets_select on public.academy_video_assets
  for select using (course_id is not null and public.academy_manages_course(course_id));
drop policy if exists academy_video_assets_write on public.academy_video_assets;
create policy academy_video_assets_write on public.academy_video_assets
  for all using (course_id is not null and public.academy_manages_course(course_id))
  with check (course_id is not null and public.academy_manages_course(course_id));

-- Pedidos
drop policy if exists academy_orders_select on public.academy_orders;
create policy academy_orders_select on public.academy_orders
  for select using (user_id = auth.uid() or public.academy_is_admin());

-- Matrículas: aluno lê a própria; instrutor vê alunos dos seus cursos.
drop policy if exists academy_enrollments_select on public.academy_enrollments;
create policy academy_enrollments_select on public.academy_enrollments
  for select using (
    user_id = auth.uid()
    or public.academy_is_admin()
    or public.academy_manages_course(course_id)
  );

-- Progresso
drop policy if exists academy_progress_select on public.academy_lesson_progress;
create policy academy_progress_select on public.academy_lesson_progress
  for select using (user_id = auth.uid() or public.academy_manages_course(public.academy_course_for_lesson(lesson_id)));

-- Avaliações
drop policy if exists academy_reviews_select on public.academy_reviews;
create policy academy_reviews_select on public.academy_reviews
  for select using (status = 'published' or user_id = auth.uid() or public.academy_manages_course(course_id));
drop policy if exists academy_reviews_insert on public.academy_reviews;
create policy academy_reviews_insert on public.academy_reviews
  for insert with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.academy_enrollments e
      where e.course_id = academy_reviews.course_id
        and e.user_id = auth.uid()
        and e.status in ('active', 'completed')
    )
  );
drop policy if exists academy_reviews_update on public.academy_reviews;
create policy academy_reviews_update on public.academy_reviews
  for update using (user_id = auth.uid() or public.academy_manages_course(course_id))
  with check (user_id = auth.uid() or public.academy_manages_course(course_id));
drop policy if exists academy_reviews_delete on public.academy_reviews;
create policy academy_reviews_delete on public.academy_reviews
  for delete using (user_id = auth.uid() or public.academy_manages_course(course_id));

-- Favoritos
drop policy if exists academy_favorites_select on public.academy_favorites;
create policy academy_favorites_select on public.academy_favorites
  for select using (user_id = auth.uid());
drop policy if exists academy_favorites_insert on public.academy_favorites;
create policy academy_favorites_insert on public.academy_favorites
  for insert with check (user_id = auth.uid());
drop policy if exists academy_favorites_delete on public.academy_favorites;
create policy academy_favorites_delete on public.academy_favorites
  for delete using (user_id = auth.uid());

-- Questionários: respostas corretas nunca são expostas ao cliente.
drop policy if exists academy_quizzes_select on public.academy_quizzes;
create policy academy_quizzes_select on public.academy_quizzes
  for select using (public.academy_manages_course(course_id));
drop policy if exists academy_quizzes_write on public.academy_quizzes;
create policy academy_quizzes_write on public.academy_quizzes
  for all using (public.academy_manages_course(course_id))
  with check (public.academy_manages_course(course_id));

drop policy if exists academy_questions_select on public.academy_quiz_questions;
create policy academy_questions_select on public.academy_quiz_questions
  for select using (
    exists (
      select 1 from public.academy_quizzes q
      where q.id = quiz_id and public.academy_manages_course(q.course_id)
    )
  );
drop policy if exists academy_questions_write on public.academy_quiz_questions;
create policy academy_questions_write on public.academy_quiz_questions
  for all using (
    exists (
      select 1 from public.academy_quizzes q
      where q.id = quiz_id and public.academy_manages_course(q.course_id)
    )
  )
  with check (
    exists (
      select 1 from public.academy_quizzes q
      where q.id = quiz_id and public.academy_manages_course(q.course_id)
    )
  );

drop policy if exists academy_options_select on public.academy_quiz_options;
create policy academy_options_select on public.academy_quiz_options
  for select using (
    exists (
      select 1
      from public.academy_quiz_questions qq
      join public.academy_quizzes q on q.id = qq.quiz_id
      where qq.id = question_id and public.academy_manages_course(q.course_id)
    )
  );
drop policy if exists academy_options_write on public.academy_quiz_options;
create policy academy_options_write on public.academy_quiz_options
  for all using (
    exists (
      select 1
      from public.academy_quiz_questions qq
      join public.academy_quizzes q on q.id = qq.quiz_id
      where qq.id = question_id and public.academy_manages_course(q.course_id)
    )
  )
  with check (
    exists (
      select 1
      from public.academy_quiz_questions qq
      join public.academy_quizzes q on q.id = qq.quiz_id
      where qq.id = question_id and public.academy_manages_course(q.course_id)
    )
  );

drop policy if exists academy_attempts_select on public.academy_quiz_attempts;
create policy academy_attempts_select on public.academy_quiz_attempts
  for select using (
    user_id = auth.uid()
    or public.academy_is_admin()
    or exists (
      select 1 from public.academy_quizzes q
      where q.id = quiz_id and public.academy_manages_course(q.course_id)
    )
  );

-- Certificados: leitura própria; emissão apenas pelo backend.
drop policy if exists academy_certificates_select on public.academy_certificates;
create policy academy_certificates_select on public.academy_certificates
  for select using (
    user_id = auth.uid()
    or public.academy_is_admin()
    or (course_id is not null and public.academy_manages_course(course_id))
  );

-- Auditoria
drop policy if exists academy_audit_select on public.academy_audit_logs;
create policy academy_audit_select on public.academy_audit_logs
  for select using (public.academy_is_admin());

-- Grants explícitos (RLS continua valendo)
grant select, insert, update, delete on public.academy_categories to authenticated;
grant select, insert, update, delete on public.academy_instructors to authenticated;
grant select, insert, update, delete on public.academy_courses to authenticated;
grant select, insert, update, delete on public.academy_modules to authenticated;
grant select, insert, update, delete on public.academy_lessons to authenticated;
grant select, insert, update, delete on public.academy_lesson_materials to authenticated;
grant select, insert, update, delete on public.academy_video_assets to authenticated;
grant select on public.academy_orders to authenticated;
grant select on public.academy_enrollments to authenticated;
grant select on public.academy_lesson_progress to authenticated;
grant select, insert, update, delete on public.academy_reviews to authenticated;
grant select, insert, delete on public.academy_favorites to authenticated;
grant select, insert, update, delete on public.academy_quizzes to authenticated;
grant select, insert, update, delete on public.academy_quiz_questions to authenticated;
grant select, insert, update, delete on public.academy_quiz_options to authenticated;
grant select on public.academy_quiz_attempts to authenticated;
grant select on public.academy_certificates to authenticated;
grant select on public.academy_audit_logs to authenticated;

grant execute on function public.academy_is_admin() to authenticated;
grant execute on function public.academy_manages_course(uuid) to authenticated;
grant execute on function public.academy_has_course_access(uuid) to authenticated;
grant execute on function public.academy_course_for_lesson(uuid) to authenticated;
grant execute on function public.academy_enrollment_for_course(uuid) to authenticated;
