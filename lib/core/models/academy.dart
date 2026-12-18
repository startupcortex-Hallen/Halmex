enum AcademyLevel { beginner, intermediate, advanced }

AcademyLevel academyLevelFromString(String? value) {
  return switch ((value ?? '').toLowerCase()) {
    'intermediate' ||
    'intermediario' ||
    'intermediário' => AcademyLevel.intermediate,
    'advanced' || 'avancado' || 'avançado' => AcademyLevel.advanced,
    _ => AcademyLevel.beginner,
  };
}

String academyLevelValue(AcademyLevel level) => switch (level) {
  AcademyLevel.beginner => 'beginner',
  AcademyLevel.intermediate => 'intermediate',
  AcademyLevel.advanced => 'advanced',
};

String academyLevelLabel(String? value) =>
    switch (academyLevelFromString(value)) {
      AcademyLevel.beginner => 'Iniciante',
      AcademyLevel.intermediate => 'Intermediário',
      AcademyLevel.advanced => 'Avançado',
    };

String academyFormatDuration(int seconds) {
  if (seconds <= 0) return '—';
  final hours = seconds ~/ 3600;
  final minutes = ((seconds % 3600) / 60).ceil();
  if (hours == 0) return '${minutes}min';
  if (minutes == 0) return '${hours}h';
  return '${hours}h ${minutes}min';
}

String academyFormatWorkload(int minutes) {
  if (minutes <= 0) return '—';
  if (minutes < 60) return '${minutes}min';
  final hours = minutes ~/ 60;
  final remaining = minutes % 60;
  return remaining == 0 ? '${hours}h' : '${hours}h ${remaining}min';
}

class AcademyCategory {
  const AcademyCategory({
    required this.id,
    required this.name,
    required this.slug,
    this.description = '',
    this.icon,
    this.sortOrder = 0,
    this.active = true,
  });

  final String id;
  final String name;
  final String slug;
  final String description;
  final String? icon;
  final int sortOrder;
  final bool active;

  factory AcademyCategory.fromMap(Map<String, dynamic> map) => AcademyCategory(
    id: _str(map['id']),
    name: _str(map['name'], fallback: 'Categoria'),
    slug: _str(map['slug']),
    description: _str(map['description']),
    icon: _nullableStr(map['icon']),
    sortOrder: _int(map['sort_order']),
    active: _bool(map['active'], fallback: true),
  );
}

class AcademyInstructor {
  const AcademyInstructor({
    required this.id,
    required this.name,
    this.slug = '',
    this.title = '',
    this.bio = '',
    this.avatarUrl,
    this.active = true,
  });

  final String id;
  final String name;
  final String slug;
  final String title;
  final String bio;
  final String? avatarUrl;
  final bool active;

  factory AcademyInstructor.fromMap(Map<String, dynamic> map) =>
      AcademyInstructor(
        id: _str(map['id']),
        name: _str(map['name'], fallback: 'Instrutor'),
        slug: _str(map['slug']),
        title: _str(map['title']),
        bio: _str(map['bio']),
        avatarUrl: _nullableStr(map['avatar_url']),
        active: _bool(map['active'], fallback: true),
      );
}

class AcademyCourse {
  const AcademyCourse({
    required this.id,
    required this.title,
    required this.slug,
    this.categoryId,
    this.categoryName,
    this.categorySlug,
    this.instructorId,
    this.instructorName = 'HALMEX Academy',
    this.instructorAvatarUrl,
    this.instructorTitle,
    this.instructorBio,
    this.subtitle = '',
    this.description = '',
    this.coverUrl,
    this.level = 'beginner',
    this.language = 'pt-BR',
    this.priceCents = 0,
    this.isFree = false,
    this.status = 'draft',
    this.featured = false,
    this.workloadMinutes = 0,
    this.certificateEnabled = true,
    this.lessonsCount = 0,
    this.modulesCount = 0,
    this.durationSeconds = 0,
    this.studentsCount = 0,
    this.ratingAverage = 0,
    this.ratingCount = 0,
    this.isEnrolled = false,
    this.isFavorite = false,
    this.publishedAt,
    this.createdAt,
  });

  final String id;
  final String title;
  final String slug;
  final String? categoryId;
  final String? categoryName;
  final String? categorySlug;
  final String? instructorId;
  final String instructorName;
  final String? instructorAvatarUrl;
  final String? instructorTitle;
  final String? instructorBio;
  final String subtitle;
  final String description;
  final String? coverUrl;
  final String level;
  final String language;
  final int priceCents;
  final bool isFree;
  final String status;
  final bool featured;
  final int workloadMinutes;
  final bool certificateEnabled;
  final int lessonsCount;
  final int modulesCount;
  final int durationSeconds;
  final int studentsCount;
  final double ratingAverage;
  final int ratingCount;
  final bool isEnrolled;
  final bool isFavorite;
  final DateTime? publishedAt;
  final DateTime? createdAt;

  bool get isPaid => !isFree && priceCents > 0;
  bool get isPublished => status == 'published';
  String get levelLabel => academyLevelLabel(level);
  String get durationLabel => academyFormatDuration(durationSeconds);

  AcademyCourse copyWith({
    bool? isEnrolled,
    bool? isFavorite,
    double? ratingAverage,
    int? ratingCount,
    int? studentsCount,
  }) {
    return AcademyCourse(
      id: id,
      title: title,
      slug: slug,
      categoryId: categoryId,
      categoryName: categoryName,
      categorySlug: categorySlug,
      instructorId: instructorId,
      instructorName: instructorName,
      instructorAvatarUrl: instructorAvatarUrl,
      instructorTitle: instructorTitle,
      instructorBio: instructorBio,
      subtitle: subtitle,
      description: description,
      coverUrl: coverUrl,
      level: level,
      language: language,
      priceCents: priceCents,
      isFree: isFree,
      status: status,
      featured: featured,
      workloadMinutes: workloadMinutes,
      certificateEnabled: certificateEnabled,
      lessonsCount: lessonsCount,
      modulesCount: modulesCount,
      durationSeconds: durationSeconds,
      studentsCount: studentsCount ?? this.studentsCount,
      ratingAverage: ratingAverage ?? this.ratingAverage,
      ratingCount: ratingCount ?? this.ratingCount,
      isEnrolled: isEnrolled ?? this.isEnrolled,
      isFavorite: isFavorite ?? this.isFavorite,
      publishedAt: publishedAt,
      createdAt: createdAt,
    );
  }

  factory AcademyCourse.fromMap(Map<String, dynamic> map) => AcademyCourse(
    id: _str(map['id']),
    title: _str(map['title'], fallback: 'Curso'),
    slug: _str(map['slug']),
    categoryId: _nullableStr(map['category_id']),
    categoryName: _nullableStr(map['category_name']),
    categorySlug: _nullableStr(map['category_slug']),
    instructorId: _nullableStr(map['instructor_id']),
    instructorName: _str(map['instructor_name'], fallback: 'HALMEX Academy'),
    instructorAvatarUrl: _nullableStr(map['instructor_avatar_url']),
    instructorTitle: _nullableStr(map['instructor_title']),
    instructorBio: _nullableStr(map['instructor_bio']),
    subtitle: _str(map['subtitle']),
    description: _str(map['description']),
    coverUrl: _nullableStr(map['cover_url']),
    level: _str(map['level'], fallback: 'beginner'),
    language: _str(map['language'], fallback: 'pt-BR'),
    priceCents: _int(map['price_cents']),
    isFree: _bool(map['is_free']),
    status: _str(map['status'], fallback: 'draft'),
    featured: _bool(map['featured']),
    workloadMinutes: _int(map['workload_minutes']),
    certificateEnabled: _bool(map['certificate_enabled'], fallback: true),
    lessonsCount: _int(map['lessons_count']),
    modulesCount: _int(map['modules_count']),
    durationSeconds: _int(map['duration_seconds']),
    studentsCount: _int(map['students_count']),
    ratingAverage: _double(map['rating_average']),
    ratingCount: _int(map['rating_count']),
    isEnrolled: _bool(map['is_enrolled']),
    isFavorite: _bool(map['is_favorite']),
    publishedAt: _date(map['published_at']),
    createdAt: _date(map['created_at']),
  );
}

class AcademyCatalogResult {
  const AcademyCatalogResult({required this.total, required this.courses});

  final int total;
  final List<AcademyCourse> courses;

  factory AcademyCatalogResult.fromMap(Map<String, dynamic> map) =>
      AcademyCatalogResult(
        total: _int(map['total']),
        courses: _list(
          map['courses'],
        ).map((item) => AcademyCourse.fromMap(_map(item))).toList(),
      );
}

class AcademyVideoInfo {
  const AcademyVideoInfo({
    this.status = 'pending',
    this.durationSeconds = 0,
    this.thumbnailUrl,
    this.hasVideo = false,
  });

  final String status;
  final int durationSeconds;
  final String? thumbnailUrl;
  final bool hasVideo;

  factory AcademyVideoInfo.fromMap(Map<String, dynamic> map) =>
      AcademyVideoInfo(
        status: _str(map['status'], fallback: 'pending'),
        durationSeconds: _int(map['duration_seconds']),
        thumbnailUrl: _nullableStr(map['thumbnail_url']),
        hasVideo: _bool(map['has_video']),
      );
}

class AcademyMaterial {
  const AcademyMaterial({
    required this.id,
    required this.title,
    this.description = '',
    this.kind = 'link',
    this.url,
    this.requiresSignedUrl = false,
  });

  final String id;
  final String title;
  final String description;
  final String kind;
  final String? url;
  final bool requiresSignedUrl;

  factory AcademyMaterial.fromMap(Map<String, dynamic> map) => AcademyMaterial(
    id: _str(map['id']),
    title: _str(map['title'], fallback: 'Material'),
    description: _str(map['description']),
    kind: _str(map['kind'], fallback: 'link'),
    url: _nullableStr(map['url']),
    requiresSignedUrl: _bool(map['requires_signed_url']),
  );
}

class AcademyLessonProgress {
  const AcademyLessonProgress({
    this.positionSeconds = 0,
    this.watchedSeconds = 0,
    this.completed = false,
  });

  final int positionSeconds;
  final int watchedSeconds;
  final bool completed;

  factory AcademyLessonProgress.fromMap(Map<String, dynamic> map) =>
      AcademyLessonProgress(
        positionSeconds: _int(map['position_seconds']),
        watchedSeconds: _int(map['watched_seconds']),
        completed: _bool(map['completed']),
      );
}

class AcademyLesson {
  const AcademyLesson({
    required this.id,
    required this.moduleId,
    required this.courseId,
    required this.title,
    this.description = '',
    this.sortOrder = 0,
    this.durationSeconds = 0,
    this.isFreePreview = false,
    this.isPublished = true,
    this.isLocked = false,
    this.progress,
    this.materials = const [],
    this.video,
    this.quizId,
  });

  final String id;
  final String moduleId;
  final String courseId;
  final String title;
  final String description;
  final int sortOrder;
  final int durationSeconds;
  final bool isFreePreview;
  final bool isPublished;
  final bool isLocked;
  final AcademyLessonProgress? progress;
  final List<AcademyMaterial> materials;
  final AcademyVideoInfo? video;
  final String? quizId;

  bool get completed => progress?.completed ?? false;
  bool get hasVideo => video?.hasVideo ?? false;
  String get durationLabel => academyFormatDuration(durationSeconds);

  factory AcademyLesson.fromMap(Map<String, dynamic> map) => AcademyLesson(
    id: _str(map['id']),
    moduleId: _str(map['module_id']),
    courseId: _str(map['course_id']),
    title: _str(map['title'], fallback: 'Aula'),
    description: _str(map['description']),
    sortOrder: _int(map['sort_order']),
    durationSeconds: _int(map['duration_seconds']),
    isFreePreview: _bool(map['is_free_preview']),
    isPublished: _bool(map['is_published'], fallback: true),
    isLocked: _bool(map['is_locked']),
    progress: map['progress'] is Map
        ? AcademyLessonProgress.fromMap(_map(map['progress']))
        : null,
    materials: _list(
      map['materials'],
    ).map((item) => AcademyMaterial.fromMap(_map(item))).toList(),
    video: map['video'] is Map
        ? AcademyVideoInfo.fromMap(_map(map['video']))
        : null,
    quizId: _nullableStr(map['quiz_id']),
  );
}

class AcademyModule {
  const AcademyModule({
    required this.id,
    required this.courseId,
    required this.title,
    this.description = '',
    this.sortOrder = 0,
    this.lessons = const [],
  });

  final String id;
  final String courseId;
  final String title;
  final String description;
  final int sortOrder;
  final List<AcademyLesson> lessons;

  factory AcademyModule.fromMap(Map<String, dynamic> map) => AcademyModule(
    id: _str(map['id']),
    courseId: _str(map['course_id']),
    title: _str(map['title'], fallback: 'Módulo'),
    description: _str(map['description']),
    sortOrder: _int(map['sort_order']),
    lessons: _list(
      map['lessons'],
    ).map((item) => AcademyLesson.fromMap(_map(item))).toList(),
  );
}

class AcademyReview {
  const AcademyReview({
    required this.id,
    required this.courseId,
    required this.rating,
    this.userName = 'Aluno',
    this.avatarUrl,
    this.comment = '',
    this.createdAt,
  });

  final String id;
  final String courseId;
  final int rating;
  final String userName;
  final String? avatarUrl;
  final String comment;
  final DateTime? createdAt;

  factory AcademyReview.fromMap(Map<String, dynamic> map) => AcademyReview(
    id: _str(map['id']),
    courseId: _str(map['course_id']),
    rating: _int(map['rating']),
    userName: _str(map['user_name'], fallback: 'Aluno'),
    avatarUrl: _nullableStr(map['avatar_url']),
    comment: _str(map['comment']),
    createdAt: _date(map['created_at']),
  );
}

class AcademyQuizSummary {
  const AcademyQuizSummary({
    required this.id,
    required this.title,
    this.courseId = '',
    this.lessonId,
    this.description = '',
    this.passingScore = 70,
    this.maxAttempts = 0,
  });

  final String id;
  final String title;
  final String courseId;
  final String? lessonId;
  final String description;
  final int passingScore;
  final int maxAttempts;

  factory AcademyQuizSummary.fromMap(Map<String, dynamic> map) =>
      AcademyQuizSummary(
        id: _str(map['id']),
        title: _str(map['title'], fallback: 'Questionário'),
        courseId: _str(map['course_id']),
        lessonId: _nullableStr(map['lesson_id']),
        description: _str(map['description']),
        passingScore: _int(map['passing_score'], fallback: 70),
        maxAttempts: _int(map['max_attempts']),
      );
}

class AcademyEnrollment {
  const AcademyEnrollment({
    required this.id,
    required this.courseId,
    this.userId = '',
    this.status = 'active',
    this.source = 'purchase',
    this.progressPercent = 0,
    this.lastLessonId,
    this.nextLessonId,
    this.enrolledAt,
    this.completedAt,
    this.updatedAt,
    this.course,
    this.certificate,
  });

  final String id;
  final String courseId;
  final String userId;
  final String status;
  final String source;
  final double progressPercent;
  final String? lastLessonId;
  final String? nextLessonId;
  final DateTime? enrolledAt;
  final DateTime? completedAt;
  final DateTime? updatedAt;
  final AcademyCourse? course;
  final AcademyCertificate? certificate;

  bool get isCompleted => status == 'completed' || progressPercent >= 100;
  double get progress => (progressPercent / 100).clamp(0, 1);

  factory AcademyEnrollment.fromMap(Map<String, dynamic> map) =>
      AcademyEnrollment(
        id: _str(map['id']),
        courseId: _str(map['course_id']),
        userId: _str(map['user_id']),
        status: _str(map['status'], fallback: 'active'),
        source: _str(map['source'], fallback: 'purchase'),
        progressPercent: _double(map['progress_percent']),
        lastLessonId: _nullableStr(map['last_lesson_id']),
        nextLessonId: _nullableStr(map['next_lesson_id']),
        enrolledAt: _date(map['enrolled_at']),
        completedAt: _date(map['completed_at']),
        updatedAt: _date(map['updated_at']),
        course: map['course'] is Map
            ? AcademyCourse.fromMap(_map(map['course']))
            : null,
        certificate: map['certificate'] is Map
            ? AcademyCertificate.fromMap(_map(map['certificate']))
            : null,
      );
}

class AcademyCertificate {
  const AcademyCertificate({
    required this.id,
    required this.code,
    required this.studentName,
    required this.courseTitle,
    this.courseId,
    this.courseSlug,
    this.courseCoverUrl,
    this.workloadMinutes = 0,
    this.issuedAt,
    this.revokedAt,
  });

  final String id;
  final String code;
  final String studentName;
  final String courseTitle;
  final String? courseId;
  final String? courseSlug;
  final String? courseCoverUrl;
  final int workloadMinutes;
  final DateTime? issuedAt;
  final DateTime? revokedAt;

  bool get isRevoked => revokedAt != null;
  String get workloadLabel => academyFormatWorkload(workloadMinutes);

  factory AcademyCertificate.fromMap(Map<String, dynamic> map) =>
      AcademyCertificate(
        id: _str(map['id']),
        code: _str(map['code']),
        studentName: _str(map['student_name'], fallback: 'Aluno'),
        courseTitle: _str(map['course_title'], fallback: 'Curso'),
        courseId: _nullableStr(map['course_id']),
        courseSlug: _nullableStr(map['course_slug']),
        courseCoverUrl: _nullableStr(map['course_cover_url']),
        workloadMinutes: _int(map['workload_minutes']),
        issuedAt: _date(map['issued_at']),
        revokedAt: _date(map['revoked_at']),
      );
}

class AcademyCourseDetail {
  const AcademyCourseDetail({
    required this.course,
    this.instructor,
    this.category,
    this.modules = const [],
    this.reviews = const [],
    this.quizzes = const [],
    this.enrollment,
    this.certificate,
    this.hasAccess = false,
    this.hasActivePlan = true,
  });

  final AcademyCourse course;
  final AcademyInstructor? instructor;
  final AcademyCategory? category;
  final List<AcademyModule> modules;
  final List<AcademyReview> reviews;
  final List<AcademyQuizSummary> quizzes;
  final AcademyEnrollment? enrollment;
  final AcademyCertificate? certificate;
  final bool hasAccess;
  final bool hasActivePlan;

  List<AcademyLesson> get lessons =>
      modules.expand((module) => module.lessons).toList();

  AcademyLesson? lessonById(String id) {
    for (final module in modules) {
      for (final lesson in module.lessons) {
        if (lesson.id == id) return lesson;
      }
    }
    return null;
  }

  int get completedLessons =>
      lessons.where((lesson) => lesson.completed).length;

  factory AcademyCourseDetail.fromMap(Map<String, dynamic> map) {
    final courseMap = _map(map['course']);
    return AcademyCourseDetail(
      course: AcademyCourse.fromMap(courseMap),
      instructor: map['instructor'] is Map
          ? AcademyInstructor.fromMap(_map(map['instructor']))
          : null,
      category: map['category'] is Map
          ? AcademyCategory.fromMap(_map(map['category']))
          : null,
      modules: _list(
        map['modules'],
      ).map((item) => AcademyModule.fromMap(_map(item))).toList(),
      reviews: _list(
        map['reviews'],
      ).map((item) => AcademyReview.fromMap(_map(item))).toList(),
      quizzes: _list(
        map['quizzes'],
      ).map((item) => AcademyQuizSummary.fromMap(_map(item))).toList(),
      enrollment: map['enrollment'] is Map
          ? AcademyEnrollment.fromMap(_map(map['enrollment']))
          : null,
      certificate: map['certificate'] is Map
          ? AcademyCertificate.fromMap(_map(map['certificate']))
          : null,
      hasAccess: _bool(map['has_access']),
      hasActivePlan: map['has_active_plan'] is bool
          ? map['has_active_plan'] as bool
          : true,
    );
  }
}

class AcademyQuizOption {
  const AcademyQuizOption({required this.id, required this.label});

  final String id;
  final String label;

  factory AcademyQuizOption.fromMap(Map<String, dynamic> map) =>
      AcademyQuizOption(id: _str(map['id']), label: _str(map['label']));
}

class AcademyQuizQuestion {
  const AcademyQuizQuestion({
    required this.id,
    required this.prompt,
    this.points = 1,
    this.options = const [],
  });

  final String id;
  final String prompt;
  final int points;
  final List<AcademyQuizOption> options;

  factory AcademyQuizQuestion.fromMap(Map<String, dynamic> map) =>
      AcademyQuizQuestion(
        id: _str(map['id']),
        prompt: _str(map['prompt']),
        points: _int(map['points'], fallback: 1),
        options: _list(
          map['options'],
        ).map((item) => AcademyQuizOption.fromMap(_map(item))).toList(),
      );
}

class AcademyQuiz {
  const AcademyQuiz({
    required this.id,
    required this.title,
    this.description = '',
    this.passingScore = 70,
    this.maxAttempts = 0,
    this.questions = const [],
  });

  final String id;
  final String title;
  final String description;
  final int passingScore;
  final int maxAttempts;
  final List<AcademyQuizQuestion> questions;

  factory AcademyQuiz.fromMap(Map<String, dynamic> map) => AcademyQuiz(
    id: _str(map['id']),
    title: _str(map['title'], fallback: 'Questionário'),
    description: _str(map['description']),
    passingScore: _int(map['passing_score'], fallback: 70),
    maxAttempts: _int(map['max_attempts']),
    questions: _list(
      map['questions'],
    ).map((item) => AcademyQuizQuestion.fromMap(_map(item))).toList(),
  );
}

class AcademyQuizResultItem {
  const AcademyQuizResultItem({
    required this.questionId,
    required this.correct,
    this.explanation = '',
  });

  final String questionId;
  final bool correct;
  final String explanation;

  factory AcademyQuizResultItem.fromMap(Map<String, dynamic> map) =>
      AcademyQuizResultItem(
        questionId: _str(map['question_id']),
        correct: _bool(map['correct']),
        explanation: _str(map['explanation']),
      );
}

class AcademyQuizAttemptResult {
  const AcademyQuizAttemptResult({
    required this.score,
    required this.passed,
    required this.passingScore,
    this.results = const [],
  });

  final double score;
  final bool passed;
  final int passingScore;
  final List<AcademyQuizResultItem> results;

  factory AcademyQuizAttemptResult.fromMap(Map<String, dynamic> map) =>
      AcademyQuizAttemptResult(
        score: _double(map['score']),
        passed: _bool(map['passed']),
        passingScore: _int(map['passing_score'], fallback: 70),
        results: _list(
          map['results'],
        ).map((item) => AcademyQuizResultItem.fromMap(_map(item))).toList(),
      );
}

class AcademyCheckoutResult {
  const AcademyCheckoutResult({
    required this.enrollment,
    this.order,
    this.demo = false,
    this.alreadyEnrolled = false,
  });

  final AcademyEnrollment enrollment;
  final Map<String, dynamic>? order;
  final bool demo;
  final bool alreadyEnrolled;

  factory AcademyCheckoutResult.fromMap(Map<String, dynamic> map) =>
      AcademyCheckoutResult(
        enrollment: AcademyEnrollment.fromMap(_map(map['enrollment'])),
        order: map['order'] is Map ? _map(map['order']) : null,
        demo: _bool(map['demo']),
        alreadyEnrolled: _bool(map['already_enrolled']),
      );
}

class AcademyPlayback {
  const AcademyPlayback({
    required this.lessonId,
    required this.provider,
    this.hlsUrl,
    this.mp4Url,
    this.embedUrl,
    this.thumbnailUrl,
    this.durationSeconds = 0,
    this.expiresAt,
  });

  final String lessonId;
  final String provider;
  final String? hlsUrl;
  final String? mp4Url;
  final String? embedUrl;
  final String? thumbnailUrl;
  final int durationSeconds;
  final DateTime? expiresAt;

  String? get bestUrl => hlsUrl ?? mp4Url;

  factory AcademyPlayback.fromMap(Map<String, dynamic> map) => AcademyPlayback(
    lessonId: _str(map['lesson_id']),
    provider: _str(map['provider'], fallback: 'external'),
    hlsUrl: _nullableStr(map['hls_url'] ?? map['hlsUrl']),
    mp4Url: _nullableStr(map['mp4_url'] ?? map['mp4Url']),
    embedUrl: _nullableStr(map['embed_url'] ?? map['embedUrl']),
    thumbnailUrl: _nullableStr(map['thumbnail_url'] ?? map['thumbnailUrl']),
    durationSeconds: _int(map['duration_seconds'] ?? map['durationSeconds']),
    expiresAt: _date(map['expires_at'] ?? map['expiresAt']),
  );
}

class AcademyAdminDashboard {
  const AcademyAdminDashboard({
    this.courses = 0,
    this.publishedCourses = 0,
    this.draftCourses = 0,
    this.archivedCourses = 0,
    this.enrollments = 0,
    this.activeEnrollments = 0,
    this.completedEnrollments = 0,
    this.students = 0,
    this.certificates = 0,
    this.categories = 0,
    this.instructors = 0,
    this.reviews = 0,
    this.pendingReviews = 0,
    this.videosProcessing = 0,
    this.videosFailed = 0,
    this.revenueCents = 0,
    this.revenue30dCents = 0,
    this.completionRate = 0,
    this.recentEnrollments = const [],
    this.topCourses = const [],
    this.recentAudit = const [],
  });

  final int courses;
  final int publishedCourses;
  final int draftCourses;
  final int archivedCourses;
  final int enrollments;
  final int activeEnrollments;
  final int completedEnrollments;
  final int students;
  final int certificates;
  final int categories;
  final int instructors;
  final int reviews;
  final int pendingReviews;
  final int videosProcessing;
  final int videosFailed;
  final int revenueCents;
  final int revenue30dCents;
  final double completionRate;
  final List<Map<String, dynamic>> recentEnrollments;
  final List<Map<String, dynamic>> topCourses;
  final List<Map<String, dynamic>> recentAudit;

  factory AcademyAdminDashboard.fromMap(Map<String, dynamic> map) =>
      AcademyAdminDashboard(
        courses: _int(map['courses']),
        publishedCourses: _int(map['published_courses']),
        draftCourses: _int(map['draft_courses']),
        archivedCourses: _int(map['archived_courses']),
        enrollments: _int(map['enrollments']),
        activeEnrollments: _int(map['active_enrollments']),
        completedEnrollments: _int(map['completed_enrollments']),
        students: _int(map['students']),
        certificates: _int(map['certificates']),
        categories: _int(map['categories']),
        instructors: _int(map['instructors']),
        reviews: _int(map['reviews']),
        pendingReviews: _int(map['pending_reviews']),
        videosProcessing: _int(map['videos_processing']),
        videosFailed: _int(map['videos_failed']),
        revenueCents: _int(map['revenue_cents']),
        revenue30dCents: _int(map['revenue_30d_cents']),
        completionRate: _double(map['completion_rate']),
        recentEnrollments: _list(map['recent_enrollments']).map(_map).toList(),
        topCourses: _list(map['top_courses']).map(_map).toList(),
        recentAudit: _list(map['recent_audit']).map(_map).toList(),
      );
}

class AcademyCertificateVerification {
  const AcademyCertificateVerification({
    required this.valid,
    this.code,
    this.studentName,
    this.courseTitle,
    this.workloadMinutes = 0,
    this.issuedAt,
  });

  final bool valid;
  final String? code;
  final String? studentName;
  final String? courseTitle;
  final int workloadMinutes;
  final DateTime? issuedAt;

  factory AcademyCertificateVerification.fromMap(Map<String, dynamic> map) =>
      AcademyCertificateVerification(
        valid: _bool(map['valid']),
        code: _nullableStr(map['code']),
        studentName: _nullableStr(map['student_name']),
        courseTitle: _nullableStr(map['course_title']),
        workloadMinutes: _int(map['workload_minutes']),
        issuedAt: _date(map['issued_at']),
      );
}

class AcademyVideoUploadTicket {
  const AcademyVideoUploadTicket({
    required this.assetId,
    required this.provider,
    required this.providerVideoId,
    this.uploadUrl,
    this.uploadMethod = 'POST',
    this.uploadHeaders = const {},
    this.uploadProtocol = 'binary',
    this.expiresAt,
  });

  final String assetId;
  final String provider;
  final String providerVideoId;
  final String? uploadUrl;
  final String uploadMethod;
  final Map<String, String> uploadHeaders;
  final String uploadProtocol;
  final DateTime? expiresAt;

  factory AcademyVideoUploadTicket.fromMap(Map<String, dynamic> map) {
    final asset = _map(map['asset']);
    final ticket = _map(map['ticket']);
    return AcademyVideoUploadTicket(
      assetId: _str(asset['id']),
      provider: _str(ticket['provider']),
      providerVideoId: _str(
        ticket['providerVideoId'] ?? ticket['provider_video_id'],
      ),
      uploadUrl: _nullableStr(ticket['uploadUrl'] ?? ticket['upload_url']),
      uploadMethod: _str(
        ticket['uploadMethod'] ?? ticket['upload_method'],
        fallback: 'POST',
      ),
      uploadHeaders: _stringMap(
        ticket['uploadHeaders'] ?? ticket['upload_headers'],
      ),
      uploadProtocol: _str(
        ticket['uploadProtocol'] ?? ticket['upload_protocol'],
        fallback: 'binary',
      ),
      expiresAt: _date(ticket['expiresAt'] ?? ticket['expires_at']),
    );
  }
}

Map<String, dynamic> _map(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<dynamic> _list(dynamic value) => value is List ? value : const [];

String _str(dynamic value, {String fallback = ''}) {
  if (value == null) return fallback;
  final text = value.toString();
  return text.isEmpty ? fallback : text;
}

String? _nullableStr(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

int _int(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

double _double(dynamic value, {double fallback = 0}) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

bool _bool(dynamic value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) return value.toLowerCase() == 'true' || value == '1';
  return fallback;
}

DateTime? _date(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

Map<String, String> _stringMap(dynamic value) {
  final map = _map(value);
  return map.map((key, item) => MapEntry(key, item?.toString() ?? ''));
}
