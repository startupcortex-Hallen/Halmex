import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

import { getServiceClient, getUserClient, requireUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import { userHasActiveSubscription } from '../_shared/subscriptions.ts';
import {
  createVideoProvider,
  type VideoProvider,
  type VideoProviderName,
} from '../_shared/video_providers.ts';

type Payload = Record<string, any>;

type FieldType = 'string' | 'string?' | 'number' | 'number?' | 'boolean' | 'boolean?' | 'uuid' | 'uuid?' | 'json';

interface EntityConfig {
  table: string;
  fields: Record<string, FieldType>;
  orderColumn?: string;
  ascending?: boolean;
  slugFrom?: string;
  readOnly?: boolean;
}

const ENTITY_CONFIG: Record<string, EntityConfig> = {
  academy_categories: {
    table: 'academy_categories',
    fields: {
      name: 'string',
      slug: 'string?',
      description: 'string',
      icon: 'string?',
      sort_order: 'number',
      active: 'boolean',
    },
    orderColumn: 'sort_order',
    ascending: true,
    slugFrom: 'name',
  },
  academy_instructors: {
    table: 'academy_instructors',
    fields: {
      user_id: 'uuid?',
      name: 'string',
      slug: 'string?',
      title: 'string',
      bio: 'string',
      avatar_url: 'string?',
      email: 'string?',
      active: 'boolean',
      sort_order: 'number',
    },
    orderColumn: 'sort_order',
    ascending: true,
    slugFrom: 'name',
  },
  academy_courses: {
    table: 'academy_courses',
    fields: {
      category_id: 'uuid?',
      instructor_id: 'uuid?',
      title: 'string',
      slug: 'string?',
      subtitle: 'string',
      description: 'string',
      cover_url: 'string?',
      level: 'string',
      language: 'string',
      price_cents: 'number',
      is_free: 'boolean',
      status: 'string',
      featured: 'boolean',
      workload_minutes: 'number',
      certificate_enabled: 'boolean',
    },
    orderColumn: 'created_at',
    ascending: false,
    slugFrom: 'title',
  },
  academy_modules: {
    table: 'academy_modules',
    fields: {
      course_id: 'uuid',
      title: 'string',
      description: 'string',
      sort_order: 'number',
    },
    orderColumn: 'sort_order',
    ascending: true,
  },
  academy_lessons: {
    table: 'academy_lessons',
    fields: {
      module_id: 'uuid',
      course_id: 'uuid?',
      title: 'string',
      description: 'string',
      sort_order: 'number',
      duration_seconds: 'number',
      is_free_preview: 'boolean',
      is_published: 'boolean',
    },
    orderColumn: 'sort_order',
    ascending: true,
  },
  academy_lesson_materials: {
    table: 'academy_lesson_materials',
    fields: {
      lesson_id: 'uuid',
      title: 'string',
      description: 'string',
      kind: 'string',
      url: 'string?',
      storage_path: 'string?',
      sort_order: 'number',
    },
    orderColumn: 'sort_order',
    ascending: true,
  },
  academy_video_assets: {
    table: 'academy_video_assets',
    fields: {},
    orderColumn: 'created_at',
    ascending: false,
    readOnly: true,
  },
  academy_enrollments: {
    table: 'academy_enrollments',
    fields: {},
    orderColumn: 'created_at',
    ascending: false,
    readOnly: true,
  },
  academy_orders: {
    table: 'academy_orders',
    fields: {},
    orderColumn: 'created_at',
    ascending: false,
    readOnly: true,
  },
  academy_reviews: {
    table: 'academy_reviews',
    fields: { rating: 'number', comment: 'string', status: 'string' },
    orderColumn: 'created_at',
    ascending: false,
  },
  academy_quizzes: {
    table: 'academy_quizzes',
    fields: {
      course_id: 'uuid',
      module_id: 'uuid?',
      lesson_id: 'uuid?',
      title: 'string',
      description: 'string',
      passing_score: 'number',
      max_attempts: 'number',
      active: 'boolean',
      sort_order: 'number',
    },
    orderColumn: 'sort_order',
    ascending: true,
  },
  academy_quiz_questions: {
    table: 'academy_quiz_questions',
    fields: {
      quiz_id: 'uuid',
      prompt: 'string',
      explanation: 'string',
      points: 'number',
      sort_order: 'number',
    },
    orderColumn: 'sort_order',
    ascending: true,
  },
  academy_quiz_options: {
    table: 'academy_quiz_options',
    fields: {
      question_id: 'uuid',
      label: 'string',
      is_correct: 'boolean',
      sort_order: 'number',
    },
    orderColumn: 'sort_order',
    ascending: true,
  },
  academy_certificates: {
    table: 'academy_certificates',
    fields: {},
    orderColumn: 'issued_at',
    ascending: false,
    readOnly: true,
  },
  academy_audit_logs: {
    table: 'academy_audit_logs',
    fields: {},
    orderColumn: 'created_at',
    ascending: false,
    readOnly: true,
  },
};

const REORDERABLE = new Set([
  'academy_modules',
  'academy_lessons',
  'academy_lesson_materials',
  'academy_quiz_questions',
  'academy_quiz_options',
]);

function slugify(value: string): string {
  return value
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '') || 'academy';
}

function coerceField(type: FieldType, value: unknown): unknown {
  if (value === undefined) return undefined;
  const optional = type.endsWith('?');
  const base = type.replace('?', '');
  if (value === null || value === '') return optional ? null : base === 'string' ? '' : null;
  switch (base) {
    case 'string':
      return String(value);
    case 'number': {
      const number = Number(value);
      return Number.isFinite(number) ? Math.trunc(number) : 0;
    }
    case 'boolean':
      return value === true || value === 'true' || value === 1 || value === '1';
    case 'uuid':
      return String(value);
    case 'json':
      return value;
    default:
      return value;
  }
}

function randomCode(): string {
  const bytes = new Uint8Array(4);
  crypto.getRandomValues(bytes);
  const first = Array.from(bytes.slice(0, 2)).map((b) => b.toString(16).padStart(2, '0')).join('').toUpperCase();
  const second = Array.from(bytes.slice(2, 4)).map((b) => b.toString(16).padStart(2, '0')).join('').toUpperCase();
  return `ACD-${first}-${second}`;
}

async function logAction(
  service: SupabaseClient,
  req: Request,
  actorId: string | null,
  action: string,
  entity: string,
  entityId: string | null,
  before: unknown,
  after: unknown,
) {
  try {
    await service.from('academy_audit_logs').insert({
      actor_id: actorId,
      action,
      entity,
      entity_id: entityId,
      before: before ?? null,
      after: after ?? null,
      ip: req.headers.get('x-forwarded-for') ?? req.headers.get('cf-connecting-ip'),
      user_agent: req.headers.get('user-agent'),
    });
  } catch (error) {
    console.error('academy audit error', error);
  }
}

async function requireAdmin(req: Request) {
  const user = await requireUser(req);
  const service = getServiceClient();
  const { data, error } = await service
    .from('profiles')
    .select('is_platform_admin')
    .eq('user_id', user.id)
    .maybeSingle();
  if (error || !data?.is_platform_admin) throw new Error('Forbidden');
  return { user, service };
}

async function uniqueSlug(
  service: SupabaseClient,
  table: string,
  name: string,
  excludeId?: string | null,
): Promise<string> {
  const base = slugify(name);
  for (let attempt = 0; attempt < 20; attempt++) {
    const candidate = attempt === 0 ? base : `${base}-${Math.random().toString(36).slice(2, 7)}`;
    const { data } = await service.from(table).select('id').eq('slug', candidate).maybeSingle();
    if (!data || data.id === excludeId) return candidate;
  }
  return `${base}-${Date.now()}`;
}

async function fetchCourse(service: SupabaseClient, courseId: string) {
  const { data, error } = await service
    .from('academy_courses')
    .select('*')
    .eq('id', courseId)
    .is('deleted_at', null)
    .maybeSingle();
  if (error) throw error;
  return data;
}

async function getEnrollment(service: SupabaseClient, userId: string, courseId: string) {
  const { data, error } = await service
    .from('academy_enrollments')
    .select('*')
    .eq('user_id', userId)
    .eq('course_id', courseId)
    .maybeSingle();
  if (error) throw error;
  return data;
}

async function courseRequiresActivePlan(
  service: SupabaseClient,
  courseId: string,
): Promise<boolean> {
  const course = await fetchCourse(service, courseId);
  if (!course) return false;
  return !course.is_free && Number(course.price_cents ?? 0) > 0;
}

async function hasCourseAccess(
  service: SupabaseClient,
  userId: string,
  courseId: string,
  admin = false,
): Promise<boolean> {
  if (admin) return true;
  const enrollment = await getEnrollment(service, userId, courseId);
  if (!enrollment) return false;
  if (!['active', 'completed'].includes(enrollment.status)) return false;
  if (enrollment.expires_at && new Date(enrollment.expires_at).getTime() <= Date.now()) {
    return false;
  }
  if (await courseRequiresActivePlan(service, courseId)) {
    return userHasActiveSubscription(service, userId);
  }
  return true;
}

async function courseManager(service: SupabaseClient, userId: string, courseId: string): Promise<boolean> {
  const { data: course } = await service
    .from('academy_courses')
    .select('created_by, instructor_id')
    .eq('id', courseId)
    .maybeSingle();
  if (!course) return false;
  if (course.created_by === userId) return true;
  if (!course.instructor_id) return false;
  const { data: instructor } = await service
    .from('academy_instructors')
    .select('user_id')
    .eq('id', course.instructor_id)
    .maybeSingle();
  return instructor?.user_id === userId;
}

async function canViewLesson(
  service: SupabaseClient,
  userId: string,
  lesson: any,
): Promise<boolean> {
  if (lesson.is_free_preview) return true;
  if (await hasCourseAccess(service, userId, lesson.course_id)) return true;
  return courseManager(service, userId, lesson.course_id);
}

function providerForAsset(asset: any): { provider: VideoProviderName; instance?: VideoProvider } {
  const name = String(asset.provider ?? 'kinescope') as VideoProviderName;
  if (name === 'external') return { provider: name };
  return { provider: name, instance: createVideoProvider(name) };
}


// ---------------------------------------------------------------------------
// Ações do aluno
// ---------------------------------------------------------------------------

async function checkoutCourse(req: Request, payload: Payload) {
  const user = await requireUser(req);
  const service = getServiceClient();
  const courseId = String(payload.course_id ?? '');
  if (!courseId) throw new Error('course_id é obrigatório');

  const course = await fetchCourse(service, courseId);
  if (!course || course.status !== 'published') throw new Error('Curso indisponível');

  const existing = await getEnrollment(service, user.id, courseId);
  const existingExpired = existing?.expires_at
    ? new Date(existing.expires_at).getTime() <= Date.now()
    : false;
  if (
    existing
    && ['active', 'completed'].includes(existing.status)
    && !existingExpired
  ) {
    return { already_enrolled: true, demo: false, enrollment: existing, order: null };
  }

  const isFree = Boolean(course.is_free) || Number(course.price_cents) <= 0;
  let order: any = null;
  let demo = false;

  if (!isFree) {
    if (!(await userHasActiveSubscription(service, user.id))) {
      throw new Error('Ative um plano para comprar cursos da Academy.');
    }
    const mode = (Deno.env.get('PAYMENT_MODE') ?? 'disabled').trim().toLowerCase();
    const environment = (Deno.env.get('APP_ENV') ?? Deno.env.get('ENVIRONMENT') ?? 'production')
      .trim()
      .toLowerCase();
    if (mode !== 'simulation') {
      throw new Error('Checkout online ainda não habilitado. Configure PAYMENT_MODE=simulation apenas em desenvolvimento.');
    }
    const simulationAllowed = ['dev', 'development', 'local', 'staging', 'homolog', 'homologation'].includes(
      environment,
    );
    if (!simulationAllowed) {
      throw new Error('Pagamento simulado bloqueado em produção.');
    }
    demo = true;

    const { data: createdOrder, error: orderError } = await service
      .from('academy_orders')
      .insert({
        user_id: user.id,
        course_id: courseId,
        amount_cents: Number(course.price_cents),
        currency: 'BRL',
        status: 'paid',
        payment_mode: 'simulation',
        provider: 'simulation',
        provider_order_id: `SIM-${Date.now()}-${Math.random().toString(36).slice(2, 8).toUpperCase()}`,
        checkout_payload: {
          demo: true,
          note: 'Pagamento simulado. Nenhum valor foi cobrado.',
          price_source: 'server',
        },
        paid_at: new Date().toISOString(),
      })
      .select()
      .single();
    if (orderError) throw orderError;
    order = createdOrder;
  }

  const enrollmentValues = {
    user_id: user.id,
    course_id: courseId,
    order_id: order?.id ?? null,
    status: 'active',
    source: isFree ? 'free' : 'purchase',
    enrolled_at: new Date().toISOString(),
    expires_at: null,
    completed_at: null,
  };

  const { data: enrollment, error: enrollmentError } = existing
    ? await service
      .from('academy_enrollments')
      .update(enrollmentValues)
      .eq('id', existing.id)
      .select()
      .single()
    : await service
      .from('academy_enrollments')
      .insert(enrollmentValues)
      .select()
      .single();

  if (enrollmentError) {
    if (order?.id) {
      await service.from('academy_orders').update({ status: 'failed' }).eq('id', order.id);
    }
    throw enrollmentError;
  }

  await logAction(
    service,
    req,
    user.id,
    existing ? 'enrollment.reactivate' : 'enrollment.create',
    'academy_enrollment',
    enrollment.id,
    existing ?? null,
    enrollment,
  );

  return {
    already_enrolled: false,
    demo,
    enrollment,
    order,
    course: { id: course.id, title: course.title, price_cents: course.price_cents },
  };
}

async function getQuiz(req: Request, payload: Payload) {
  const quizId = String(payload.quiz_id ?? '');
  if (!quizId) throw new Error('quiz_id é obrigatório');
  const client = getUserClient(req);
  const { data, error } = await client.rpc('academy_quiz', { p_quiz_id: quizId });
  if (error) throw error;
  return data;
}

async function submitQuiz(req: Request, payload: Payload) {
  const user = await requireUser(req);
  const service = getServiceClient();
  const quizId = String(payload.quiz_id ?? '');
  const answers = (payload.answers ?? {}) as Record<string, string>;
  if (!quizId) throw new Error('quiz_id é obrigatório');

  const { data: quiz, error: quizError } = await service
    .from('academy_quizzes')
    .select('*')
    .eq('id', quizId)
    .eq('active', true)
    .maybeSingle();
  if (quizError) throw quizError;
  if (!quiz) throw new Error('Questionário não encontrado');

  const access = await hasCourseAccess(service, user.id, quiz.course_id)
    || await courseManager(service, user.id, quiz.course_id);
  if (!access) throw new Error('Acesso negado');

  const { data: enrollment } = await service
    .from('academy_enrollments')
    .select('id')
    .eq('user_id', user.id)
    .eq('course_id', quiz.course_id)
    .in('status', ['active', 'completed'])
    .maybeSingle();

  if (Number(quiz.max_attempts) > 0) {
    const { count } = await service
      .from('academy_quiz_attempts')
      .select('id', { count: 'exact', head: true })
      .eq('quiz_id', quizId)
      .eq('user_id', user.id);
    if ((count ?? 0) >= Number(quiz.max_attempts)) {
      throw new Error('Limite de tentativas atingido');
    }
  }

  const { data: questions, error: questionsError } = await service
    .from('academy_quiz_questions')
    .select('id,prompt,explanation,points,sort_order')
    .eq('quiz_id', quizId)
    .order('sort_order');
  if (questionsError) throw questionsError;
  if (!questions || questions.length === 0) throw new Error('Questionário sem perguntas');

  const questionIds = questions.map((question: any) => question.id);
  const { data: options, error: optionsError } = await service
    .from('academy_quiz_options')
    .select('id,question_id,is_correct')
    .in('question_id', questionIds);
  if (optionsError) throw optionsError;

  const correctByQuestion = new Map<string, Set<string>>();
  for (const option of options ?? []) {
    const set = correctByQuestion.get(option.question_id) ?? new Set<string>();
    if (option.is_correct) set.add(option.id);
    correctByQuestion.set(option.question_id, set);
  }

  let score = 0;
  let totalPoints = 0;
  let earnedPoints = 0;
  const results: any[] = [];
  const sanitizedAnswers: Record<string, string> = {};

  for (const question of questions) {
    const points = Number(question.points ?? 1);
    totalPoints += points;
    const selected = String(answers[question.id] ?? '');
    if (selected) sanitizedAnswers[question.id] = selected;
    const correctOptions = correctByQuestion.get(question.id) ?? new Set<string>();
    const correct = Boolean(selected) && correctOptions.has(selected);
    if (correct) earnedPoints += points;
    results.push({
      question_id: question.id,
      correct,
      explanation: question.explanation ?? '',
    });
  }

  score = totalPoints > 0 ? Math.round((earnedPoints / totalPoints) * 10000) / 100 : 0;
  const passed = score >= Number(quiz.passing_score ?? 70);

  const { data: attempt, error: attemptError } = await service
    .from('academy_quiz_attempts')
    .insert({
      quiz_id: quizId,
      user_id: user.id,
      enrollment_id: enrollment?.id ?? null,
      answers: sanitizedAnswers,
      score,
      passed,
      finished_at: new Date().toISOString(),
    })
    .select()
    .single();
  if (attemptError) throw attemptError;

  await logAction(service, req, user.id, 'quiz.submit', 'academy_quiz', quizId, null, {
    attempt_id: attempt.id,
    score,
    passed,
  });

  return {
    attempt_id: attempt.id,
    score,
    passed,
    passing_score: Number(quiz.passing_score ?? 70),
    earned_points: earnedPoints,
    total_points: totalPoints,
    results,
  };
}

async function issueCertificate(req: Request, payload: Payload) {
  const user = await requireUser(req);
  const service = getServiceClient();
  const courseId = String(payload.course_id ?? '');
  if (!courseId) throw new Error('course_id é obrigatório');

  const course = await fetchCourse(service, courseId);
  if (!course) throw new Error('Curso não encontrado');
  if (!course.certificate_enabled) throw new Error('Curso não emite certificado');

  const { data: enrollment, error: enrollmentError } = await service
    .from('academy_enrollments')
    .select('*')
    .eq('user_id', user.id)
    .eq('course_id', courseId)
    .in('status', ['active', 'completed'])
    .maybeSingle();
  if (enrollmentError) throw enrollmentError;
  if (!enrollment) throw new Error('Matrícula não encontrada');

  const { data: existing } = await service
    .from('academy_certificates')
    .select('*')
    .eq('enrollment_id', enrollment.id)
    .is('revoked_at', null)
    .maybeSingle();
  if (existing) return existing;

  const { data: publishedLessons } = await service
    .from('academy_lessons')
    .select('id')
    .eq('course_id', courseId)
    .eq('is_published', true);
  const publishedLessonIds = new Set((publishedLessons ?? []).map((row: any) => row.id));
  const { data: completedProgress } = await service
    .from('academy_lesson_progress')
    .select('lesson_id')
    .eq('enrollment_id', enrollment.id)
    .eq('completed', true);
  const completed = (completedProgress ?? []).filter((row: any) => publishedLessonIds.has(row.lesson_id)).length;

  if (publishedLessonIds.size === 0 || completed < publishedLessonIds.size) {
    throw new Error('Conclua todas as aulas antes de emitir o certificado');
  }

  const { data: profile } = await service
    .from('profiles')
    .select('name,email')
    .eq('user_id', user.id)
    .maybeSingle();
  const studentName = String(profile?.name ?? user.email ?? 'Aluno');

  const { data: certificate, error } = await service
    .from('academy_certificates')
    .insert({
      enrollment_id: enrollment.id,
      user_id: user.id,
      course_id: courseId,
      code: randomCode(),
      student_name: studentName,
      course_title: course.title,
      workload_minutes: Number(course.workload_minutes ?? 0),
      metadata: { source: 'academy-api' },
    })
    .select()
    .single();
  if (error) throw error;

  await service
    .from('academy_enrollments')
    .update({ status: 'completed', completed_at: new Date().toISOString() })
    .eq('id', enrollment.id);

  await logAction(service, req, user.id, 'certificate.issue', 'academy_certificate', certificate.id, null, certificate);
  return certificate;
}

async function verifyCertificate(payload: Payload) {
  const code = String(payload.code ?? '').trim();
  if (!code) return { valid: false };
  const service = getServiceClient();
  const { data, error } = await service
    .from('academy_certificates')
    .select('code,student_name,course_title,workload_minutes,issued_at,revoked_at')
    .eq('code', code.toUpperCase())
    .maybeSingle();
  if (error) throw error;
  if (!data || data.revoked_at) return { valid: false };
  return {
    valid: true,
    code: data.code,
    student_name: data.student_name,
    course_title: data.course_title,
    workload_minutes: data.workload_minutes,
    issued_at: data.issued_at,
  };
}

async function playback(req: Request, payload: Payload) {
  const user = await requireUser(req);
  const service = getServiceClient();
  const lessonId = String(payload.lesson_id ?? '');
  if (!lessonId) throw new Error('lesson_id é obrigatório');

  const { data: lesson, error: lessonError } = await service
    .from('academy_lessons')
    .select('id,course_id,module_id,title,duration_seconds,is_free_preview,is_published')
    .eq('id', lessonId)
    .maybeSingle();
  if (lessonError) throw lessonError;
  if (!lesson || !lesson.is_published) throw new Error('Aula não encontrada');

  const course = await fetchCourse(service, lesson.course_id);
  if (!course || course.status !== 'published') throw new Error('Curso indisponível');

  const canView = await canViewLesson(service, user.id, lesson);
  if (!canView) throw new Error('Matrícula necessária para assistir esta aula');

  const { data: asset, error: assetError } = await service
    .from('academy_video_assets')
    .select('*')
    .eq('lesson_id', lessonId)
    .neq('status', 'deleted')
    .order('updated_at', { ascending: false })
    .limit(1)
    .maybeSingle();
  if (assetError) throw assetError;
  if (!asset) throw new Error('Vídeo ainda não cadastrado para esta aula');
  if (asset.status !== 'ready') {
    throw new Error(asset.status === 'failed' ? 'Falha no processamento do vídeo' : 'Vídeo em processamento');
  }

  const { provider, instance } = providerForAsset(asset);
  if (provider === 'external') {
    const external = await createVideoProvider('external').getPlayback(asset.provider_video_id, {
      metadata: asset.metadata ?? {},
    });
    return { ...external, lesson_id: lessonId, asset_id: asset.id };
  }
  if (!instance) throw new Error('Provedor de vídeo não configurado');

  const result = await instance.getPlayback(asset.provider_video_id, {
    ttlSeconds: 3600,
    userId: user.id,
    metadata: asset.metadata ?? {},
  });

  return {
    ...result,
    provider,
    lesson_id: lessonId,
    asset_id: asset.id,
    thumbnail_url: result.thumbnailUrl ?? asset.thumbnail_url,
    duration_seconds: result.durationSeconds || asset.duration_seconds,
  };
}

async function materialUrl(req: Request, payload: Payload) {
  const user = await requireUser(req);
  const service = getServiceClient();
  const materialId = String(payload.material_id ?? '');
  if (!materialId) throw new Error('material_id é obrigatório');

  const { data: material, error } = await service
    .from('academy_lesson_materials')
    .select('*')
    .eq('id', materialId)
    .maybeSingle();
  if (error) throw error;
  if (!material) throw new Error('Material não encontrado');

  const { data: lesson } = await service
    .from('academy_lessons')
    .select('id,course_id,is_free_preview,is_published')
    .eq('id', material.lesson_id)
    .maybeSingle();
  if (!lesson || !lesson.is_published) throw new Error('Aula não encontrada');

  const canView = await canViewLesson(service, user.id, lesson);
  if (!canView) throw new Error('Matrícula necessária para acessar o material');

  if (material.storage_path) {
    const { data: signed, error: signedError } = await service.storage
      .from('academy-materials')
      .createSignedUrl(material.storage_path, 3600);
    if (signedError) throw signedError;
    return {
      url: signed.signedUrl,
      expires_at: new Date(Date.now() + 3600 * 1000).toISOString(),
      kind: material.kind,
    };
  }

  if (!material.url) throw new Error('Material sem arquivo ou link');
  return { url: material.url, expires_at: null, kind: material.kind };
}

async function toggleFavorite(req: Request, payload: Payload) {
  const user = await requireUser(req);
  const service = getServiceClient();
  const courseId = String(payload.course_id ?? '');
  if (!courseId) throw new Error('course_id é obrigatório');
  const course = await fetchCourse(service, courseId);
  if (!course || course.status !== 'published') throw new Error('Curso indisponível');

  const { data: existing } = await service
    .from('academy_favorites')
    .select('course_id')
    .eq('user_id', user.id)
    .eq('course_id', courseId)
    .maybeSingle();

  if (existing) {
    const { error } = await service
      .from('academy_favorites')
      .delete()
      .eq('user_id', user.id)
      .eq('course_id', courseId);
    if (error) throw error;
    return { favorite: false };
  }

  const { error } = await service.from('academy_favorites').insert({
    user_id: user.id,
    course_id: courseId,
  });
  if (error) throw error;
  return { favorite: true };
}

// ---------------------------------------------------------------------------
// Ações administrativas
// ---------------------------------------------------------------------------

async function adminDashboard(service: SupabaseClient) {
  const count = async (table: string, apply?: (query: any) => any) => {
    let query = service.from(table).select('id', { count: 'exact', head: true });
    if (apply) query = apply(query);
    const { count: value } = await query;
    return value ?? 0;
  };

  const [
    courses,
    publishedCourses,
    draftCourses,
    archivedCourses,
    enrollments,
    activeEnrollments,
    completedEnrollments,
    certificates,
    categories,
    instructors,
    reviews,
    pendingReviews,
    videosProcessing,
    videosFailed,
  ] = await Promise.all([
    count('academy_courses', (q) => q.is('deleted_at', null)),
    count('academy_courses', (q) => q.eq('status', 'published').is('deleted_at', null)),
    count('academy_courses', (q) => q.eq('status', 'draft').is('deleted_at', null)),
    count('academy_courses', (q) => q.eq('status', 'archived').is('deleted_at', null)),
    count('academy_enrollments'),
    count('academy_enrollments', (q) => q.eq('status', 'active')),
    count('academy_enrollments', (q) => q.eq('status', 'completed')),
    count('academy_certificates', (q) => q.is('revoked_at', null)),
    count('academy_categories'),
    count('academy_instructors'),
    count('academy_reviews'),
    count('academy_reviews', (q) => q.eq('status', 'pending')),
    count('academy_video_assets', (q) => q.in('status', ['pending', 'uploading', 'processing'])),
    count('academy_video_assets', (q) => q.eq('status', 'failed')),
  ]);

  const { data: orders } = await service
    .from('academy_orders')
    .select('amount_cents,status,paid_at,created_at')
    .eq('status', 'paid');
  const revenueCents = (orders ?? []).reduce((sum: number, order: any) => sum + Number(order.amount_cents ?? 0), 0);
  const since = Date.now() - 30 * 86400000;
  const revenue30dCents = (orders ?? [])
    .filter((order: any) => new Date(order.paid_at ?? order.created_at).getTime() >= since)
    .reduce((sum: number, order: any) => sum + Number(order.amount_cents ?? 0), 0);

  const { data: enrollmentRows } = await service
    .from('academy_enrollments')
    .select('id,user_id,course_id,status,progress_percent,created_at,updated_at')
    .in('status', ['active', 'completed']);
  const uniqueStudents = new Set((enrollmentRows ?? []).map((row: any) => row.user_id)).size;
  const completionRate = enrollmentRows && enrollmentRows.length > 0
    ? Math.round((enrollmentRows.filter((row: any) => row.status === 'completed').length / enrollmentRows.length) * 1000) / 10
    : 0;

  const { data: recent } = await service
    .from('academy_enrollments')
    .select('id,user_id,course_id,status,progress_percent,created_at')
    .order('created_at', { ascending: false })
    .limit(8);
  const courseIds = [...new Set((recent ?? []).map((row: any) => row.course_id))];
  const userIds = [...new Set((recent ?? []).map((row: any) => row.user_id))];
  const { data: courseRows } = courseIds.length
    ? await service.from('academy_courses').select('id,title').in('id', courseIds)
    : { data: [] };
  const { data: profileRows } = userIds.length
    ? await service.from('profiles').select('user_id,name,email').in('user_id', userIds)
    : { data: [] };
  const courseMap = new Map((courseRows ?? []).map((row: any) => [row.id, row]));
  const profileMap = new Map((profileRows ?? []).map((row: any) => [row.user_id, row]));

  const { data: audit } = await service
    .from('academy_audit_logs')
    .select('*')
    .order('created_at', { ascending: false })
    .limit(8);

  const enrollmentCountByCourse = new Map<string, number>();
  for (const row of enrollmentRows ?? []) {
    enrollmentCountByCourse.set(row.course_id, (enrollmentCountByCourse.get(row.course_id) ?? 0) + 1);
  }
  const topCourseIds = [...enrollmentCountByCourse.entries()]
    .sort((a, b) => b[1] - a[1])
    .slice(0, 5)
    .map(([id]) => id);
  const { data: topCourses } = topCourseIds.length
    ? await service.from('academy_courses').select('id,title,status').in('id', topCourseIds)
    : { data: [] };

  return {
    courses,
    published_courses: publishedCourses,
    draft_courses: draftCourses,
    archived_courses: archivedCourses,
    enrollments,
    active_enrollments: activeEnrollments,
    completed_enrollments: completedEnrollments,
    students: uniqueStudents,
    certificates,
    categories,
    instructors,
    reviews,
    pending_reviews: pendingReviews,
    videos_processing: videosProcessing,
    videos_failed: videosFailed,
    revenue_cents: revenueCents,
    revenue_30d_cents: revenue30dCents,
    completion_rate: completionRate,
    recent_enrollments: (recent ?? []).map((row: any) => ({
      ...row,
      course_title: courseMap.get(row.course_id)?.title ?? 'Curso',
      student_name: profileMap.get(row.user_id)?.name ?? profileMap.get(row.user_id)?.email ?? 'Aluno',
    })),
    top_courses: (topCourses ?? []).map((course: any) => ({
      ...course,
      enrollments: enrollmentCountByCourse.get(course.id) ?? 0,
    })).sort((a: any, b: any) => b.enrollments - a.enrollments),
    recent_audit: audit ?? [],
  };
}

async function adminList(service: SupabaseClient, payload: Payload) {
  const entity = String(payload.entity ?? '');
  const config = ENTITY_CONFIG[entity];
  if (!config) throw new Error('Entidade inválida');
  let query = service.from(config.table).select('*');
  if (entity === 'academy_courses') {
    query = query.is('deleted_at', null);
  }
  query = query.order(config.orderColumn ?? 'created_at', { ascending: config.ascending ?? false }).limit(500);
  const { data, error } = await query;
  if (error) throw error;
  return data ?? [];
}

async function adminRefs(service: SupabaseClient) {
  const [categories, instructors, courses, modules, lessons, quizzes, questions, profiles] = await Promise.all([
    service.from('academy_categories').select('id,name,slug,active,sort_order').order('sort_order'),
    service.from('academy_instructors').select('id,name,slug,active,sort_order').order('sort_order'),
    service.from('academy_courses').select('id,title,slug,status,category_id,instructor_id,price_cents,is_free').is('deleted_at', null).order('created_at', { ascending: false }),
    service.from('academy_modules').select('id,course_id,title,sort_order').order('sort_order'),
    service.from('academy_lessons').select('id,module_id,course_id,title,sort_order,duration_seconds,is_published').order('sort_order'),
    service.from('academy_quizzes').select('id,course_id,title,lesson_id,active,sort_order').order('sort_order'),
    service.from('academy_quiz_questions').select('id,quiz_id,prompt,sort_order').order('sort_order'),
    service.from('profiles').select('user_id,name,email').order('name').limit(1000),
  ]);
  return {
    categories: categories.data ?? [],
    instructors: instructors.data ?? [],
    courses: courses.data ?? [],
    modules: modules.data ?? [],
    lessons: lessons.data ?? [],
    quizzes: quizzes.data ?? [],
    questions: questions.data ?? [],
    profiles: profiles.data ?? [],
  };
}

async function adminSave(req: Request, payload: Payload) {
  const { user, service } = await requireAdmin(req);
  const entity = String(payload.entity ?? '');
  const config = ENTITY_CONFIG[entity];
  if (!config) throw new Error('Entidade inválida');
  if (config.readOnly) throw new Error('Entidade somente leitura');

  const id = payload.id ? String(payload.id) : null;
  const rawValues = (payload.values ?? {}) as Payload;
  const values: Payload = {};

  for (const [field, type] of Object.entries(config.fields)) {
    const coerced = coerceField(type, rawValues[field]);
    if (coerced !== undefined) values[field] = coerced;
  }

  const existing = id
    ? (await service.from(config.table).select('*').eq('id', id).maybeSingle()).data
    : null;

  if (id && !existing) throw new Error('Registro não encontrado');

  const slugName = config.slugFrom ? String(values[config.slugFrom] ?? existing?.[config.slugFrom] ?? '') : '';
  if (config.slugFrom) {
    values.slug = await uniqueSlug(service, config.table, String(values.slug ?? existing?.slug ?? slugName), id);
  }

  if (entity === 'academy_courses') {
    if (values.is_free === true) values.price_cents = 0;
    if (values.price_cents === 0) values.is_free = true;
    if (values.status === 'published') {
      values.published_at = existing?.published_at ?? new Date().toISOString();
      values.archived_at = null;
    }
    if (values.status === 'archived' && !existing?.archived_at) {
      values.archived_at = new Date().toISOString();
    }
    if (!id) values.created_by = user.id;
  }

  if (entity === 'academy_lessons' && values.module_id) {
    const { data: module } = await service
      .from('academy_modules')
      .select('course_id')
      .eq('id', values.module_id)
      .maybeSingle();
    if (!module) throw new Error('Módulo não encontrado');
    values.course_id = module.course_id;
  }

  if (entity === 'academy_quizzes') {
    if (values.lesson_id) {
      const { data: lesson } = await service
        .from('academy_lessons')
        .select('course_id')
        .eq('id', values.lesson_id)
        .maybeSingle();
      if (lesson) {
        values.course_id = lesson.course_id;
        values.module_id = null;
      }
    } else if (values.module_id) {
      const { data: module } = await service
        .from('academy_modules')
        .select('course_id')
        .eq('id', values.module_id)
        .maybeSingle();
      if (module) values.course_id = module.course_id;
    }
  }

  if (entity === 'academy_categories' || entity === 'academy_instructors' || entity === 'academy_modules' ||
      entity === 'academy_lessons' || entity === 'academy_quizzes') {
    values.updated_at = new Date().toISOString();
  }

  let saved: any;
  if (id) {
    const { data, error } = await service.from(config.table).update(values).eq('id', id).select().single();
    if (error) throw error;
    saved = data;
    await logAction(service, req, user.id, 'update', entity, id, existing, saved);
  } else {
    const { data, error } = await service.from(config.table).insert(values).select().single();
    if (error) throw error;
    saved = data;
    await logAction(service, req, user.id, 'create', entity, saved.id, null, saved);
  }

  if (entity === 'academy_quiz_options' && saved.is_correct === true) {
    await service
      .from('academy_quiz_options')
      .update({ is_correct: false })
      .eq('question_id', saved.question_id)
      .neq('id', saved.id);
  }

  return saved;
}

async function adminDelete(req: Request, payload: Payload) {
  const { user, service } = await requireAdmin(req);
  const entity = String(payload.entity ?? '');
  const id = String(payload.id ?? '');
  const config = ENTITY_CONFIG[entity];
  if (!config) throw new Error('Entidade inválida');
  if (config.readOnly) throw new Error('Entidade somente leitura');
  if (!id) throw new Error('id é obrigatório');

  const { data: before } = await service.from(config.table).select('*').eq('id', id).maybeSingle();
  if (!before) throw new Error('Registro não encontrado');

  if (entity === 'academy_courses') {
    const { data, error } = await service
      .from('academy_courses')
      .update({
        deleted_at: new Date().toISOString(),
        status: 'archived',
        archived_at: new Date().toISOString(),
      })
      .eq('id', id)
      .select()
      .single();
    if (error) throw error;
    await logAction(service, req, user.id, 'archive/delete', entity, id, before, data);
    return { archived: true, data };
  }

  if (entity === 'academy_lessons' || entity === 'academy_modules' || entity === 'academy_video_assets') {
    let assets: any[] = [];
    if (entity === 'academy_video_assets') {
      assets = [before];
    } else if (entity === 'academy_lessons') {
      const { data } = await service
        .from('academy_video_assets')
        .select('*')
        .eq('lesson_id', id)
        .neq('status', 'deleted');
      assets = data ?? [];
    } else {
      const { data: moduleLessons } = await service
        .from('academy_lessons')
        .select('id')
        .eq('module_id', id);
      const lessonIds = (moduleLessons ?? []).map((lesson: any) => lesson.id);
      if (lessonIds.length > 0) {
        const { data } = await service
          .from('academy_video_assets')
          .select('*')
          .in('lesson_id', lessonIds)
          .neq('status', 'deleted');
        assets = data ?? [];
      }
    }
    for (const asset of assets) {
      if (!asset || asset.provider === 'external') continue;
      try {
        await createVideoProvider(asset.provider as VideoProviderName).deleteVideo(asset.provider_video_id);
      } catch (error) {
        console.error('video cleanup failed', asset.id, error);
      }
    }
  }

  const { error } = await service.from(config.table).delete().eq('id', id);
  if (error) throw error;
  await logAction(service, req, user.id, 'delete', entity, id, before, null);
  return { deleted: true };
}

async function adminPublish(req: Request, payload: Payload) {
  const { user, service } = await requireAdmin(req);
  const courseId = String(payload.course_id ?? '');
  const status = String(payload.status ?? 'published');
  if (!courseId) throw new Error('course_id é obrigatório');
  if (!['draft', 'published', 'archived'].includes(status)) throw new Error('Status inválido');

  const { data: before } = await service.from('academy_courses').select('*').eq('id', courseId).maybeSingle();
  if (!before) throw new Error('Curso não encontrado');

  const values: Payload = { status };
  if (status === 'published') {
    values.published_at = before.published_at ?? new Date().toISOString();
    values.archived_at = null;
    values.deleted_at = null;
  }
  if (status === 'archived') values.archived_at = new Date().toISOString();

  const { data, error } = await service
    .from('academy_courses')
    .update(values)
    .eq('id', courseId)
    .select()
    .single();
  if (error) throw error;
  await logAction(service, req, user.id, `course.${status}`, 'academy_courses', courseId, before, data);
  return data;
}

async function adminReorder(req: Request, payload: Payload) {
  const { user, service } = await requireAdmin(req);
  const entity = String(payload.entity ?? '');
  const id = String(payload.id ?? '');
  const direction = String(payload.direction ?? 'up');
  if (!REORDERABLE.has(entity)) throw new Error('Entidade não reordenável');
  if (!id) throw new Error('id é obrigatório');

  const config = ENTITY_CONFIG[entity];
  const { data: row, error } = await service.from(config.table).select('*').eq('id', id).maybeSingle();
  if (error) throw error;
  if (!row) throw new Error('Registro não encontrado');

  const parentField =
    entity === 'academy_modules' ? 'course_id'
      : entity === 'academy_lessons' ? 'module_id'
        : entity === 'academy_lesson_materials' ? 'lesson_id'
          : entity === 'academy_quiz_questions' ? 'quiz_id'
            : 'question_id';

  let query = service
    .from(config.table)
    .select('*')
    .eq(parentField, row[parentField]);
  query = direction === 'up'
    ? query.lt('sort_order', row.sort_order).order('sort_order', { ascending: false }).limit(1)
    : query.gt('sort_order', row.sort_order).order('sort_order', { ascending: true }).limit(1);
  const { data: siblingRows, error: siblingError } = await query;
  if (siblingError) throw siblingError;
  const sibling = siblingRows?.[0];

  if (!sibling) {
    const newOrder = direction === 'up'
      ? Math.max(Number(row.sort_order) - 1, 0)
      : Number(row.sort_order) + 1;
    await service.from(config.table).update({ sort_order: newOrder }).eq('id', id);
    return { reordered: true };
  }

  await service.from(config.table).update({ sort_order: sibling.sort_order }).eq('id', row.id);
  await service.from(config.table).update({ sort_order: row.sort_order }).eq('id', sibling.id);
  await logAction(service, req, user.id, `reorder.${direction}`, entity, id, row, {
    sibling_id: sibling.id,
  });
  return { reordered: true };
}

async function adminEnrollmentStatus(req: Request, payload: Payload) {
  const { user, service } = await requireAdmin(req);
  const enrollmentId = String(payload.enrollment_id ?? '');
  const status = String(payload.status ?? 'active');
  if (!enrollmentId || !['active', 'completed', 'canceled', 'expired'].includes(status)) {
    throw new Error('Dados inválidos');
  }
  const { data: before } = await service
    .from('academy_enrollments')
    .select('*')
    .eq('id', enrollmentId)
    .maybeSingle();
  if (!before) throw new Error('Matrícula não encontrada');
  const { data, error } = await service
    .from('academy_enrollments')
    .update({
      status,
      completed_at: status === 'completed'
        ? before.completed_at ?? new Date().toISOString()
        : null,
    })
    .eq('id', enrollmentId)
    .select()
    .single();
  if (error) throw error;
  await logAction(service, req, user.id, 'enrollment.status', 'academy_enrollments', enrollmentId, before, data);
  return data;
}

async function adminEnroll(req: Request, payload: Payload) {
  const { user, service } = await requireAdmin(req);
  const courseId = String(payload.course_id ?? '');
  const targetUserId = String(payload.user_id ?? '').trim();
  const email = String(payload.email ?? '').trim();
  if (!courseId) throw new Error('course_id é obrigatório');

  let userId = targetUserId;
  if (!userId && email) {
    const { data: profile } = await service
      .from('profiles')
      .select('user_id')
      .ilike('email', email)
      .maybeSingle();
    userId = profile?.user_id ?? '';
  }
  if (!userId) throw new Error('Aluno não encontrado');

  const course = await fetchCourse(service, courseId);
  if (!course) throw new Error('Curso não encontrado');

  const { data: existing } = await service
    .from('academy_enrollments')
    .select('*')
    .eq('user_id', userId)
    .eq('course_id', courseId)
    .maybeSingle();

  const values = {
    user_id: userId,
    course_id: courseId,
    status: 'active',
    source: 'admin',
    enrolled_at: new Date().toISOString(),
  };

  const { data, error } = existing
    ? await service.from('academy_enrollments').update(values).eq('id', existing.id).select().single()
    : await service.from('academy_enrollments').insert(values).select().single();
  if (error) throw error;

  await logAction(service, req, user.id, 'enrollment.admin', 'academy_enrollments', data.id, existing, data);
  return data;
}

async function adminReviewStatus(req: Request, payload: Payload) {
  const { user, service } = await requireAdmin(req);
  const reviewId = String(payload.review_id ?? '');
  const status = String(payload.status ?? 'published');
  if (!reviewId || !['pending', 'published', 'hidden'].includes(status)) throw new Error('Dados inválidos');
  const { data: before } = await service.from('academy_reviews').select('*').eq('id', reviewId).maybeSingle();
  const { data, error } = await service
    .from('academy_reviews')
    .update({ status })
    .eq('id', reviewId)
    .select()
    .single();
  if (error) throw error;
  await logAction(service, req, user.id, 'review.status', 'academy_reviews', reviewId, before, data);
  return data;
}

async function adminCertificateRevoke(req: Request, payload: Payload) {
  const { user, service } = await requireAdmin(req);
  const certificateId = String(payload.certificate_id ?? '');
  const revoke = payload.revoke !== false;
  if (!certificateId) throw new Error('certificate_id é obrigatório');
  const { data: before } = await service
    .from('academy_certificates')
    .select('*')
    .eq('id', certificateId)
    .maybeSingle();
  if (!before) throw new Error('Certificado não encontrado');
  const { data, error } = await service
    .from('academy_certificates')
    .update({ revoked_at: revoke ? new Date().toISOString() : null })
    .eq('id', certificateId)
    .select()
    .single();
  if (error) throw error;
  await logAction(
    service,
    req,
    user.id,
    revoke ? 'certificate.revoke' : 'certificate.restore',
    'academy_certificates',
    certificateId,
    before,
    data,
  );
  return data;
}

async function adminCreateVideoUpload(req: Request, payload: Payload) {
  const { user, service } = await requireAdmin(req);
  const lessonId = String(payload.lesson_id ?? '');
  const title = String(payload.title ?? '').trim();
  const filename = String(payload.filename ?? 'aula.mp4');
  const filesize = Number(payload.filesize ?? 0);
  const requestedProvider = String(payload.provider ?? '').trim() as VideoProviderName;
  if (!lessonId) throw new Error('lesson_id é obrigatório');
  if (filesize > 5 * 1024 * 1024 * 1024) {
    throw new Error('Vídeo acima do limite de 5 GB');
  }
  const extension = filename.includes('.') ? filename.split('.').pop()!.toLowerCase() : '';
  const allowedExtensions = ['mp4', 'mov', 'm4v', 'webm', 'mkv', 'avi'];
  if (extension && !allowedExtensions.includes(extension)) {
    throw new Error('Formato de vídeo não permitido');
  }
  const fileType = String(payload.file_type ?? '');
  if (fileType && !fileType.startsWith('video/') && fileType !== 'application/octet-stream') {
    throw new Error('Tipo de arquivo inválido');
  }

  const { data: lesson, error: lessonError } = await service
    .from('academy_lessons')
    .select('id,course_id,title')
    .eq('id', lessonId)
    .maybeSingle();
  if (lessonError) throw lessonError;
  if (!lesson) throw new Error('Aula não encontrada');

  const providerName = requestedProvider || (Deno.env.get('VIDEO_PROVIDER') ?? 'kinescope') as VideoProviderName;
  const provider = createVideoProvider(providerName);
  const ticket = await provider.createUpload({
    title: title || lesson.title,
    filename,
    filesize,
    fileType: String(payload.file_type ?? 'video/mp4'),
  });

  const { data: asset, error } = await service
    .from('academy_video_assets')
    .insert({
      course_id: lesson.course_id,
      lesson_id: lessonId,
      provider: ticket.provider,
      provider_video_id: ticket.providerVideoId,
      status: ticket.uploadProtocol === 'none' ? 'ready' : 'uploading',
      metadata: ticket.metadata ?? {},
    })
    .select()
    .single();

  if (error) {
    try {
      await provider.deleteVideo(ticket.providerVideoId);
    } catch (_) {
      // Best effort: o vídeo órfão pode ser removido no painel do provedor.
    }
    throw error;
  }

  await logAction(service, req, user.id, 'video.upload_start', 'academy_video_assets', asset.id, null, asset);
  return { asset, ticket };
}

async function adminRefreshVideo(req: Request, payload: Payload) {
  const { user, service } = await requireAdmin(req);
  const assetId = String(payload.asset_id ?? '');
  let query = service
    .from('academy_video_assets')
    .select('*')
    .neq('status', 'deleted')
    .limit(assetId ? 1 : 20);
  if (assetId) query = query.eq('id', assetId);
  else query = query.in('status', ['pending', 'uploading', 'processing']);

  const { data: assets, error } = await query;
  if (error) throw error;
  const updated: any[] = [];

  for (const asset of assets ?? []) {
    if (asset.provider === 'external') {
      updated.push(asset);
      continue;
    }
    try {
      const provider = createVideoProvider(asset.provider as VideoProviderName);
      const info = await provider.getVideo(asset.provider_video_id);
      const { data } = await service
        .from('academy_video_assets')
        .update({
          status: info.status,
          duration_seconds: info.durationSeconds || asset.duration_seconds,
          thumbnail_url: info.thumbnailUrl ?? asset.thumbnail_url,
          error_message: info.error ?? null,
          metadata: { ...(asset.metadata ?? {}), provider_metadata: info.metadata ?? {} },
        })
        .eq('id', asset.id)
        .select()
        .single();
      if (data) updated.push(data);
    } catch (error) {
      const { data } = await service
        .from('academy_video_assets')
        .update({ error_message: String((error as Error).message ?? error) })
        .eq('id', asset.id)
        .select()
        .single();
      if (data) updated.push(data);
    }
  }

  if (updated.length > 0) {
    await logAction(service, req, user.id, 'video.refresh', 'academy_video_assets', assetId || null, null, {
      updated: updated.length,
    });
  }
  return updated;
}

async function adminDeleteVideo(req: Request, payload: Payload) {
  const { user, service } = await requireAdmin(req);
  const assetId = String(payload.asset_id ?? '');
  if (!assetId) throw new Error('asset_id é obrigatório');
  const { data: asset } = await service
    .from('academy_video_assets')
    .select('*')
    .eq('id', assetId)
    .maybeSingle();
  if (!asset) throw new Error('Vídeo não encontrado');

  if (asset.provider !== 'external') {
    const provider = createVideoProvider(asset.provider as VideoProviderName);
    await provider.deleteVideo(asset.provider_video_id);
  }

  const { data, error } = await service
    .from('academy_video_assets')
    .update({ status: 'deleted' })
    .eq('id', assetId)
    .select()
    .single();
  if (error) throw error;
  await logAction(service, req, user.id, 'video.delete', 'academy_video_assets', assetId, asset, data);
  return { deleted: true };
}

async function adminCourseContent(service: SupabaseClient, payload: Payload) {
  const courseId = String(payload.course_id ?? '');
  if (!courseId) throw new Error('course_id é obrigatório');
  const [course, modules, lessons, materials, videos, quizzes] = await Promise.all([
    service.from('academy_courses').select('*').eq('id', courseId).maybeSingle(),
    service.from('academy_modules').select('*').eq('course_id', courseId).order('sort_order'),
    service.from('academy_lessons').select('*').eq('course_id', courseId).order('sort_order'),
    service
      .from('academy_lesson_materials')
      .select('*')
      .in(
        'lesson_id',
        (await service.from('academy_lessons').select('id').eq('course_id', courseId)).data?.map((row: any) => row.id) ?? ['00000000-0000-0000-0000-000000000000'],
      )
      .order('sort_order'),
    service.from('academy_video_assets').select('*').eq('course_id', courseId).neq('status', 'deleted').order('updated_at', { ascending: false }),
    service.from('academy_quizzes').select('*').eq('course_id', courseId).order('sort_order'),
  ]);
  if (!course.data) throw new Error('Curso não encontrado');
  return {
    course: course.data,
    modules: modules.data ?? [],
    lessons: lessons.data ?? [],
    materials: materials.data ?? [],
    videos: videos.data ?? [],
    quizzes: quizzes.data ?? [],
  };
}

// ---------------------------------------------------------------------------
// Dispatcher
// ---------------------------------------------------------------------------

async function handleAction(req: Request, action: string, payload: Payload): Promise<unknown> {
  switch (action) {
    case 'course.checkout':
      return checkoutCourse(req, payload);
    case 'course.favorite':
      return toggleFavorite(req, payload);
    case 'quiz.get':
      return getQuiz(req, payload);
    case 'quiz.submit':
      return submitQuiz(req, payload);
    case 'certificate.issue':
      return issueCertificate(req, payload);
    case 'certificate.verify':
      return verifyCertificate(payload);
    case 'video.playback':
      return playback(req, payload);
    case 'material.url':
      return materialUrl(req, payload);

    case 'admin.dashboard': {
      const { service } = await requireAdmin(req);
      return adminDashboard(service);
    }
    case 'admin.list': {
      const { service } = await requireAdmin(req);
      return adminList(service, payload);
    }
    case 'admin.refs': {
      const { service } = await requireAdmin(req);
      return adminRefs(service);
    }
    case 'admin.save':
      return adminSave(req, payload);
    case 'admin.delete':
      return adminDelete(req, payload);
    case 'admin.publish':
      return adminPublish(req, payload);
    case 'admin.reorder':
      return adminReorder(req, payload);
    case 'admin.enroll':
      return adminEnroll(req, payload);
    case 'admin.enrollment.status':
      return adminEnrollmentStatus(req, payload);
    case 'admin.review.status':
      return adminReviewStatus(req, payload);
    case 'admin.certificate.revoke':
      return adminCertificateRevoke(req, payload);
    case 'admin.course_content': {
      const { service } = await requireAdmin(req);
      return adminCourseContent(service, payload);
    }
    case 'admin.video.create_upload':
      return adminCreateVideoUpload(req, payload);
    case 'admin.video.refresh':
      return adminRefreshVideo(req, payload);
    case 'admin.video.delete':
      return adminDeleteVideo(req, payload);

    default:
      throw new Error(`Ação desconhecida: ${action}`);
  }
}

serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);

  try {
    const body = await req.json().catch(() => ({}));
    const action = String(body.action ?? '');
    const payload = (body.payload ?? {}) as Payload;
    if (!action) return errorResponse('action é obrigatório');
    const data = await handleAction(req, action, payload);
    return jsonResponse({ data });
  } catch (error) {
    console.error(error);
    const message = String((error as Error)?.message ?? error);
    if (message.includes('Unauthorized')) return errorResponse('Não autorizado', 401);
    if (message.includes('Forbidden')) return errorResponse('Acesso negado', 403);
    return errorResponse(message, 400);
  }
});

