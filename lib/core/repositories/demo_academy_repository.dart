import 'dart:typed_data';

import 'package:collection/collection.dart';

import '../errors/app_exception.dart';
import '../models/academy.dart';
import 'academy_repository.dart';

class DemoAcademyRepository implements AcademyRepository {
  DemoAcademyRepository() {
    _seed();
  }

  final List<AcademyCategory> _categories = [];
  final List<_DemoCourse> _courses = [];
  final Map<String, _DemoEnrollmentState> _enrollments = {};
  final Set<String> _favorites = {};
  final Map<String, AcademyLessonProgress> _progress = {};
  final List<AcademyCertificate> _certificates = [];

  void _seed() {
    _categories.addAll(const [
      AcademyCategory(
        id: 'cat-1',
        name: 'Comece a vender',
        slug: 'comece-a-vender',
        description: 'Fundamentos para iniciar sua operação de revenda.',
        sortOrder: 1,
      ),
      AcademyCategory(
        id: 'cat-2',
        name: 'Gestão do negócio',
        slug: 'gestao-do-negocio',
        description: 'Estoque, precificação, finanças e atendimento.',
        sortOrder: 2,
      ),
      AcademyCategory(
        id: 'cat-3',
        name: 'Marketing e vendas',
        slug: 'marketing-e-vendas',
        description: 'Conteúdo, fotografia e anúncios que vendem.',
        sortOrder: 3,
      ),
    ]);

    _courses.addAll([
      _DemoCourse(
        course: const AcademyCourse(
          id: 'course-1',
          title: 'Do zero ao primeiro lucro',
          slug: 'do-zero-ao-primeiro-lucro',
          categoryId: 'cat-1',
          categoryName: 'Comece a vender',
          categorySlug: 'comece-a-vender',
          instructorId: 'instr-1',
          instructorName: 'Equipe HALMEX',
          instructorTitle: 'Especialistas em revenda',
          subtitle: 'A base para começar a revender com segurança.',
          description:
              'Aprenda a escolher produtos, calcular margem, comprar bem e realizar sua primeira venda com lucro.',
          level: 'beginner',
          priceCents: 0,
          isFree: true,
          status: 'published',
          featured: true,
          workloadMinutes: 45,
          lessonsCount: 4,
          modulesCount: 2,
          durationSeconds: 1680,
          studentsCount: 128,
          ratingAverage: 4.8,
          ratingCount: 24,
        ),
        modules: const [
          AcademyModule(
            id: 'mod-1',
            courseId: 'course-1',
            title: 'Primeiros passos',
            description: 'Entenda o mercado e escolha seu produto.',
            sortOrder: 1,
            lessons: [
              AcademyLesson(
                id: 'lesson-1',
                moduleId: 'mod-1',
                courseId: 'course-1',
                title: 'Boas-vindas ao curso',
                description:
                    'O que você vai aprender e como aproveitar melhor as aulas.',
                sortOrder: 1,
                durationSeconds: 210,
                isFreePreview: true,
                video: AcademyVideoInfo(
                  status: 'ready',
                  durationSeconds: 210,
                  hasVideo: true,
                ),
              ),
              AcademyLesson(
                id: 'lesson-2',
                moduleId: 'mod-1',
                courseId: 'course-1',
                title: 'Como escolher seu primeiro produto',
                description:
                    'Critérios para escolher um item com boa demanda e margem.',
                sortOrder: 2,
                durationSeconds: 480,
                video: AcademyVideoInfo(
                  status: 'ready',
                  durationSeconds: 480,
                  hasVideo: true,
                ),
              ),
            ],
          ),
          AcademyModule(
            id: 'mod-2',
            courseId: 'course-1',
            title: 'Primeira venda',
            description: 'Compre, precifique e venda.',
            sortOrder: 2,
            lessons: [
              AcademyLesson(
                id: 'lesson-3',
                moduleId: 'mod-2',
                courseId: 'course-1',
                title: 'Calculando lucro de verdade',
                description: 'Custos, taxas e margem líquida sem erro.',
                sortOrder: 1,
                durationSeconds: 540,
                quizId: 'quiz-1',
                materials: [
                  AcademyMaterial(
                    id: 'mat-1',
                    title: 'Planilha de precificação',
                    description: 'Copie e adapte para os seus produtos.',
                    kind: 'link',
                    url: 'https://docs.google.com/spreadsheets/',
                  ),
                ],
                video: AcademyVideoInfo(
                  status: 'ready',
                  durationSeconds: 540,
                  hasVideo: true,
                ),
              ),
              AcademyLesson(
                id: 'lesson-4',
                moduleId: 'mod-2',
                courseId: 'course-1',
                title: 'Fechando a primeira venda',
                description: 'Atendimento, negociação e pós-venda.',
                sortOrder: 2,
                durationSeconds: 450,
                video: AcademyVideoInfo(
                  status: 'ready',
                  durationSeconds: 450,
                  hasVideo: true,
                ),
              ),
            ],
          ),
        ],
        reviews: [
          AcademyReview(
            id: 'review-1',
            courseId: 'course-1',
            rating: 5,
            userName: 'Ana Souza',
            comment:
                'Direto ao ponto. Consegui fazer minha primeira venda na mesma semana.',
            createdAt: DateTime.now().subtract(const Duration(days: 4)),
          ),
        ],
        quiz: const AcademyQuizSummary(
          id: 'quiz-1',
          courseId: 'course-1',
          lessonId: 'lesson-3',
          title: 'Quiz de precificação',
          description: 'Confira se você entendeu como calcular o lucro.',
          passingScore: 70,
        ),
      ),
      _DemoCourse(
        course: const AcademyCourse(
          id: 'course-2',
          title: 'Gestão de estoque para revenda',
          slug: 'gestao-de-estoque-para-revenda',
          categoryId: 'cat-2',
          categoryName: 'Gestão do negócio',
          categorySlug: 'gestao-do-negocio',
          instructorId: 'instr-1',
          instructorName: 'Equipe HALMEX',
          instructorTitle: 'Especialistas em revenda',
          subtitle: 'Controle entradas, saídas, custos e capital parado.',
          description:
              'Um método prático para organizar o estoque, evitar prejuízo e tomar decisões com base em números reais.',
          level: 'intermediate',
          priceCents: 9700,
          status: 'published',
          featured: true,
          workloadMinutes: 90,
          lessonsCount: 3,
          modulesCount: 2,
          durationSeconds: 5400,
          studentsCount: 76,
          ratingAverage: 4.7,
          ratingCount: 18,
        ),
        modules: const [
          AcademyModule(
            id: 'mod-3',
            courseId: 'course-2',
            title: 'Controle de estoque',
            description: 'Organize o que entra e o que sai.',
            sortOrder: 1,
            lessons: [
              AcademyLesson(
                id: 'lesson-5',
                moduleId: 'mod-3',
                courseId: 'course-2',
                title: 'Planilha de estoque na prática',
                description: 'Como registrar entradas, saídas e custos.',
                sortOrder: 1,
                durationSeconds: 600,
                isFreePreview: true,
                materials: [
                  AcademyMaterial(
                    id: 'mat-2',
                    title: 'Checklist de estoque',
                    description: 'Rotina semanal de conferência.',
                    kind: 'link',
                    url: 'https://docs.google.com/document/',
                  ),
                ],
                video: AcademyVideoInfo(
                  status: 'ready',
                  durationSeconds: 600,
                  hasVideo: true,
                ),
              ),
              AcademyLesson(
                id: 'lesson-6',
                moduleId: 'mod-3',
                courseId: 'course-2',
                title: 'Giro e capital parado',
                description: 'Identifique produtos que travam seu dinheiro.',
                sortOrder: 2,
                durationSeconds: 630,
                video: AcademyVideoInfo(
                  status: 'ready',
                  durationSeconds: 630,
                  hasVideo: true,
                ),
              ),
            ],
          ),
          AcademyModule(
            id: 'mod-4',
            courseId: 'course-2',
            title: 'Indicadores',
            description: 'Números que mostram onde está o lucro.',
            sortOrder: 2,
            lessons: [
              AcademyLesson(
                id: 'lesson-7',
                moduleId: 'mod-4',
                courseId: 'course-2',
                title: 'Margem, markdown e ruptura',
                description: 'Indicadores para decisões rápidas.',
                sortOrder: 1,
                durationSeconds: 570,
                video: AcademyVideoInfo(
                  status: 'ready',
                  durationSeconds: 570,
                  hasVideo: true,
                ),
              ),
            ],
          ),
        ],
        reviews: const [],
        quiz: null,
      ),
      _DemoCourse(
        course: const AcademyCourse(
          id: 'course-3',
          title: 'Fotografia de produtos com celular',
          slug: 'fotografia-de-produtos-com-celular',
          categoryId: 'cat-3',
          categoryName: 'Marketing e vendas',
          categorySlug: 'marketing-e-vendas',
          instructorId: 'instr-1',
          instructorName: 'Equipe HALMEX',
          instructorTitle: 'Especialistas em revenda',
          subtitle: 'Fotos melhores, anúncios mais atrativos e mais vendas.',
          description:
              'Use apenas o celular para produzir fotos limpas, iluminadas e prontas para marketplaces.',
          level: 'beginner',
          priceCents: 0,
          isFree: true,
          status: 'published',
          workloadMinutes: 35,
          lessonsCount: 2,
          modulesCount: 1,
          durationSeconds: 930,
          studentsCount: 210,
          ratingAverage: 4.9,
          ratingCount: 41,
        ),
        modules: const [
          AcademyModule(
            id: 'mod-5',
            courseId: 'course-3',
            title: 'Luz e enquadramento',
            description: 'A base de uma foto de produto.',
            sortOrder: 1,
            lessons: [
              AcademyLesson(
                id: 'lesson-8',
                moduleId: 'mod-5',
                courseId: 'course-3',
                title: 'Luz natural x artificial',
                description: 'Monte um cenário simples com o que você tem.',
                sortOrder: 1,
                durationSeconds: 420,
                isFreePreview: true,
                video: AcademyVideoInfo(
                  status: 'ready',
                  durationSeconds: 420,
                  hasVideo: true,
                ),
              ),
              AcademyLesson(
                id: 'lesson-9',
                moduleId: 'mod-5',
                courseId: 'course-3',
                title: 'Fotos que convertem nos marketplaces',
                description:
                    'Ângulos, fundo e detalhes que o comprador procura.',
                sortOrder: 2,
                durationSeconds: 510,
                video: AcademyVideoInfo(
                  status: 'ready',
                  durationSeconds: 510,
                  hasVideo: true,
                ),
              ),
            ],
          ),
        ],
        reviews: const [],
        quiz: null,
      ),
    ]);

    _favorites.add('course-3');
  }

  @override
  Future<List<AcademyCategory>> getCategories() async =>
      List.unmodifiable(_categories);

  @override
  Future<AcademyCatalogResult> getCatalog(AcademyCatalogQuery query) async {
    var courses = _courses.map((demo) => _courseCard(demo.course)).toList();
    final search = query.search.trim().toLowerCase();
    if (search.isNotEmpty) {
      courses = courses
          .where(
            (course) =>
                course.title.toLowerCase().contains(search) ||
                course.subtitle.toLowerCase().contains(search) ||
                course.instructorName.toLowerCase().contains(search),
          )
          .toList();
    }
    if ((query.categorySlug ?? '').isNotEmpty) {
      courses = courses
          .where((course) => course.categorySlug == query.categorySlug)
          .toList();
    }
    if (query.price == 'free') {
      courses = courses
          .where((course) => course.isFree || course.priceCents == 0)
          .toList();
    }
    if (query.price == 'paid') {
      courses = courses.where((course) => course.isPaid).toList();
    }
    if (query.level != 'all') {
      courses = courses.where((course) => course.level == query.level).toList();
    }
    if (query.featuredOnly) {
      courses = courses.where((course) => course.featured).toList();
    }
    if (query.favoritesOnly) {
      courses = courses.where((course) => course.isFavorite).toList();
    }
    return AcademyCatalogResult(total: courses.length, courses: courses);
  }

  @override
  Future<AcademyCourseDetail> getCourseDetail(String slug) async {
    final demo = _courses
        .where((course) => course.course.slug == slug)
        .firstOrNull;
    if (demo == null) throw const AppException('Curso não encontrado');
    final enrollment = _enrollments[demo.course.id];
    final hasAccess = enrollment != null;
    final modules = demo.modules
        .map(
          (module) => AcademyModule(
            id: module.id,
            courseId: module.courseId,
            title: module.title,
            description: module.description,
            sortOrder: module.sortOrder,
            lessons: module.lessons
                .map((lesson) => _lessonWithState(lesson, hasAccess))
                .toList(),
          ),
        )
        .toList();
    return AcademyCourseDetail(
      course: _courseCard(demo.course),
      instructor: const AcademyInstructor(
        id: 'instr-1',
        name: 'Equipe HALMEX',
        slug: 'equipe-halmex',
        title: 'Especialistas em revenda',
        bio:
            'Time que ajuda revendedores a comprar melhor, vender com margem e organizar a operação.',
      ),
      category: _categories
          .where((category) => category.id == demo.course.categoryId)
          .firstOrNull,
      modules: modules,
      reviews: demo.reviews,
      quizzes: demo.quiz == null ? const [] : [demo.quiz!],
      enrollment: enrollment == null
          ? null
          : _enrollmentModel(demo.course, enrollment),
      certificate: enrollment?.certificate,
      hasAccess: hasAccess,
    );
  }

  @override
  Future<List<AcademyEnrollment>> getMyCourses() async {
    return _enrollments.values.map((state) {
      final demo = _courses
          .where((course) => course.course.id == state.courseId)
          .first;
      return _enrollmentModel(demo.course, state);
    }).toList();
  }

  @override
  Future<List<AcademyCertificate>> getCertificates() async =>
      List.unmodifiable(_certificates);

  @override
  Future<AcademyCertificateVerification> verifyCertificate(String code) async {
    final certificate = _certificates
        .where((item) => item.code.toUpperCase() == code.trim().toUpperCase())
        .firstOrNull;
    if (certificate == null || certificate.isRevoked) {
      return const AcademyCertificateVerification(valid: false);
    }
    return AcademyCertificateVerification(
      valid: true,
      code: certificate.code,
      studentName: certificate.studentName,
      courseTitle: certificate.courseTitle,
      workloadMinutes: certificate.workloadMinutes,
      issuedAt: certificate.issuedAt,
    );
  }

  @override
  Future<AcademyCheckoutResult> checkout(String courseId) async {
    final demo = _courses
        .where((course) => course.course.id == courseId)
        .firstOrNull;
    if (demo == null) throw const AppException('Curso indisponível');
    final existing = _enrollments[courseId];
    if (existing != null) {
      return AcademyCheckoutResult(
        enrollment: _enrollmentModel(demo.course, existing),
        alreadyEnrolled: true,
      );
    }
    final state = _DemoEnrollmentState(
      id: 'enrollment-${DateTime.now().millisecondsSinceEpoch}',
      courseId: courseId,
      enrolledAt: DateTime.now(),
    );
    _enrollments[courseId] = state;
    return AcademyCheckoutResult(
      enrollment: _enrollmentModel(demo.course, state),
      demo: demo.course.isPaid,
      order: demo.course.isPaid
          ? {
              'id': 'order-demo-${DateTime.now().millisecondsSinceEpoch}',
              'status': 'paid',
              'payment_mode': 'simulation',
              'amount_cents': demo.course.priceCents,
            }
          : null,
    );
  }

  @override
  Future<bool> toggleFavorite(String courseId) async {
    if (_favorites.contains(courseId)) {
      _favorites.remove(courseId);
      return false;
    }
    _favorites.add(courseId);
    return true;
  }

  @override
  Future<AcademyPlayback> getPlayback(String lessonId) async {
    final lesson = _findLesson(lessonId);
    if (lesson == null) throw const AppException('Aula não encontrada');
    final enrolled = _enrollments.containsKey(lesson.courseId);
    if (!enrolled && !lesson.isFreePreview) {
      throw const AppException('Matrícula necessária para assistir esta aula');
    }
    const samples = [
      'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
      'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4',
      'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4',
    ];
    final index = lesson.id.hashCode.abs() % samples.length;
    return AcademyPlayback(
      lessonId: lesson.id,
      provider: 'external',
      mp4Url: samples[index],
      durationSeconds: lesson.durationSeconds,
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
    );
  }

  @override
  Future<Map<String, dynamic>> saveProgress({
    required String lessonId,
    required int positionSeconds,
    required int watchedSeconds,
    required bool completed,
  }) async {
    final lesson = _findLesson(lessonId);
    if (lesson == null) throw const AppException('Aula não encontrada');
    final state = _enrollments[lesson.courseId];
    if (state == null) throw const AppException('Matrícula necessária');

    final previous = _progress[lessonId];
    final isCompleted =
        completed ||
        (lesson.durationSeconds > 0 &&
            positionSeconds >= lesson.durationSeconds * 0.9);
    _progress[lessonId] = AcademyLessonProgress(
      positionSeconds: positionSeconds,
      watchedSeconds: (watchedSeconds > (previous?.watchedSeconds ?? 0))
          ? watchedSeconds
          : previous?.watchedSeconds ?? 0,
      completed: (previous?.completed ?? false) || isCompleted,
    );

    final demo = _courses
        .where((course) => course.course.id == lesson.courseId)
        .first;
    final allLessons = demo.modules.expand((module) => module.lessons).toList();
    final done = allLessons
        .where((item) => _progress[item.id]?.completed ?? false)
        .length;
    state.progressPercent = allLessons.isEmpty
        ? 0
        : (done / allLessons.length) * 100;
    state.lastLessonId = lessonId;
    state.completed = done >= allLessons.length && allLessons.isNotEmpty;
    if (state.completed) state.completedAt ??= DateTime.now();

    return {
      'progress_percent': state.progressPercent,
      'completed': state.completed,
      'lessons_completed': done,
      'lessons_total': allLessons.length,
    };
  }

  @override
  Future<AcademyQuiz> getQuiz(String quizId) async {
    if (quizId != 'quiz-1') {
      throw const AppException('Questionário não encontrado');
    }
    return const AcademyQuiz(
      id: 'quiz-1',
      title: 'Quiz de precificação',
      description: 'Confira se você entendeu como calcular o lucro.',
      passingScore: 70,
      questions: [
        AcademyQuizQuestion(
          id: 'q-1',
          prompt: 'Qual conta mostra o lucro líquido de uma venda?',
          options: [
            AcademyQuizOption(
              id: 'q1-a',
              label: 'Preço de venda menos todos os custos e taxas',
            ),
            AcademyQuizOption(id: 'q1-b', label: 'Apenas preço de venda'),
            AcademyQuizOption(
              id: 'q1-c',
              label: 'Custo do produto dividido por dois',
            ),
          ],
        ),
        AcademyQuizQuestion(
          id: 'q-2',
          prompt: 'Margem parada no estoque significa...',
          options: [
            AcademyQuizOption(
              id: 'q2-a',
              label: 'Dinheiro investido em itens que não vendem',
            ),
            AcademyQuizOption(id: 'q2-b', label: 'Lucro já recebido'),
          ],
        ),
      ],
    );
  }

  @override
  Future<AcademyQuizAttemptResult> submitQuiz(
    String quizId,
    Map<String, String> answers,
  ) async {
    if (quizId != 'quiz-1') {
      throw const AppException('Questionário não encontrado');
    }
    const correct = {'q-1': 'q1-a', 'q-2': 'q2-a'};
    const explanations = {
      'q-1':
          'Lucro líquido = preço de venda menos custos, taxas e despesas da venda.',
      'q-2': 'Capital parado é dinheiro investido em produto que não gira.',
    };
    final results = correct.entries
        .map(
          (entry) => AcademyQuizResultItem(
            questionId: entry.key,
            correct: answers[entry.key] == entry.value,
            explanation: explanations[entry.key] ?? '',
          ),
        )
        .toList();
    final score =
        results.where((item) => item.correct).length / results.length * 100;
    return AcademyQuizAttemptResult(
      score: score,
      passed: score >= 70,
      passingScore: 70,
      results: results,
    );
  }

  @override
  Future<AcademyCertificate> issueCertificate(String courseId) async {
    final demo = _courses
        .where((course) => course.course.id == courseId)
        .firstOrNull;
    if (demo == null) throw const AppException('Curso não encontrado');
    final state = _enrollments[courseId];
    if (state == null) throw const AppException('Matrícula não encontrada');
    final allLessons = demo.modules.expand((module) => module.lessons).toList();
    final done = allLessons
        .where((lesson) => _progress[lesson.id]?.completed ?? false)
        .length;
    if (allLessons.isEmpty || done < allLessons.length) {
      throw const AppException(
        'Conclua todas as aulas antes de emitir o certificado',
      );
    }
    if (state.certificate != null) return state.certificate!;

    final certificate = AcademyCertificate(
      id: 'cert-${DateTime.now().millisecondsSinceEpoch}',
      code: 'ACD-DEMO-${(_certificates.length + 1).toString().padLeft(4, '0')}',
      studentName: 'Aluno Demonstração',
      courseTitle: demo.course.title,
      courseId: courseId,
      courseSlug: demo.course.slug,
      workloadMinutes: demo.course.workloadMinutes,
      issuedAt: DateTime.now(),
    );
    _certificates.add(certificate);
    state.certificate = certificate;
    state.completed = true;
    state.completedAt ??= DateTime.now();
    return certificate;
  }

  @override
  Future<String> getMaterialUrl(String materialId) async {
    for (final demo in _courses) {
      for (final module in demo.modules) {
        for (final lesson in module.lessons) {
          for (final material in lesson.materials) {
            if (material.id == materialId) {
              if (material.url == null) {
                throw const AppException('Material indisponível');
              }
              return material.url!;
            }
          }
        }
      }
    }
    throw const AppException('Material não encontrado');
  }

  @override
  Future<void> saveReview({
    required String courseId,
    required int rating,
    required String comment,
  }) async {
    // No modo demo a avaliação é aceita apenas em memória e não persiste.
  }

  AcademyCourse _courseCard(AcademyCourse course) => course.copyWith(
    isEnrolled: _enrollments.containsKey(course.id),
    isFavorite: _favorites.contains(course.id),
  );

  AcademyLesson _lessonWithState(AcademyLesson lesson, bool hasAccess) {
    final progress = _progress[lesson.id];
    return AcademyLesson(
      id: lesson.id,
      moduleId: lesson.moduleId,
      courseId: lesson.courseId,
      title: lesson.title,
      description: lesson.description,
      sortOrder: lesson.sortOrder,
      durationSeconds: lesson.durationSeconds,
      isFreePreview: lesson.isFreePreview,
      isPublished: lesson.isPublished,
      isLocked: !hasAccess && !lesson.isFreePreview,
      progress: progress,
      materials: lesson.materials,
      video: lesson.video,
      quizId: lesson.quizId,
    );
  }

  AcademyEnrollment _enrollmentModel(
    AcademyCourse course,
    _DemoEnrollmentState state,
  ) {
    final demo = _courses.where((item) => item.course.id == course.id).first;
    final allLessons = demo.modules.expand((module) => module.lessons).toList();
    final next = allLessons
        .where((lesson) => !(_progress[lesson.id]?.completed ?? false))
        .firstOrNull;
    return AcademyEnrollment(
      id: state.id,
      courseId: course.id,
      userId: 'demo-user',
      status: state.completed ? 'completed' : 'active',
      source: course.isFree ? 'free' : 'purchase',
      progressPercent: state.progressPercent,
      lastLessonId: state.lastLessonId,
      nextLessonId: next?.id,
      enrolledAt: state.enrolledAt,
      completedAt: state.completedAt,
      course: _courseCard(course),
      certificate: state.certificate,
    );
  }

  AcademyLesson? _findLesson(String lessonId) {
    for (final demo in _courses) {
      for (final module in demo.modules) {
        for (final lesson in module.lessons) {
          if (lesson.id == lessonId) return lesson;
        }
      }
    }
    return null;
  }

  Never _adminUnavailable() {
    throw const AppException(
      'Administração da Academy requer conexão real com o Supabase.',
    );
  }

  @override
  Future<AcademyAdminDashboard> getAdminDashboard() async =>
      _adminUnavailable();

  @override
  Future<List<Map<String, dynamic>>> adminList(String entity) async =>
      _adminUnavailable();

  @override
  Future<Map<String, dynamic>> adminRefs() async => _adminUnavailable();

  @override
  Future<void> adminSave(
    String entity,
    Map<String, dynamic> values, {
    String? id,
  }) async => _adminUnavailable();

  @override
  Future<void> adminDelete(String entity, String id) async =>
      _adminUnavailable();

  @override
  Future<void> adminPublish(String courseId, String status) async =>
      _adminUnavailable();

  @override
  Future<void> adminReorder(String entity, String id, String direction) async =>
      _adminUnavailable();

  @override
  Future<void> adminEnroll({
    required String courseId,
    String? userId,
    String? email,
  }) async => _adminUnavailable();

  @override
  Future<void> adminEnrollmentStatus(
    String enrollmentId,
    String status,
  ) async => _adminUnavailable();

  @override
  Future<void> adminReviewStatus(String reviewId, String status) async =>
      _adminUnavailable();

  @override
  Future<void> adminRevokeCertificate(
    String certificateId, {
    bool revoke = true,
  }) async => _adminUnavailable();

  @override
  Future<AcademyVideoUploadTicket> adminCreateVideoUpload({
    required String lessonId,
    required String filename,
    String? title,
    int filesize = 0,
    String? fileType,
    String? provider,
  }) async => _adminUnavailable();

  @override
  Future<List<Map<String, dynamic>>> adminRefreshVideos({
    String? assetId,
  }) async => _adminUnavailable();

  @override
  Future<void> adminDeleteVideo(String assetId) async => _adminUnavailable();

  @override
  Future<Map<String, dynamic>> adminCourseContent(String courseId) async =>
      _adminUnavailable();

  @override
  Future<void> uploadVideoBytes(
    AcademyVideoUploadTicket ticket,
    Uint8List bytes, {
    void Function(double progress)? onProgress,
  }) async => _adminUnavailable();
}

class _DemoCourse {
  const _DemoCourse({
    required this.course,
    required this.modules,
    required this.reviews,
    required this.quiz,
  });

  final AcademyCourse course;
  final List<AcademyModule> modules;
  final List<AcademyReview> reviews;
  final AcademyQuizSummary? quiz;
}

class _DemoEnrollmentState {
  _DemoEnrollmentState({
    required this.id,
    required this.courseId,
    required this.enrolledAt,
  });

  final String id;
  final String courseId;
  final DateTime enrolledAt;
  double progressPercent = 0;
  bool completed = false;
  DateTime? completedAt;
  String? lastLessonId;
  AcademyCertificate? certificate;
}
