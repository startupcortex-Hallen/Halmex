import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:halmex/core/models/academy.dart';
import 'package:halmex/core/repositories/academy_repository.dart';
import 'package:halmex/core/repositories/demo_academy_repository.dart';
import 'package:halmex/core/theme/app_theme_spec.dart';
import 'package:halmex/core/utils/public_links.dart';
import 'package:halmex/features/academy/presentation/academy_certificate_widgets.dart';
import 'package:halmex/features/academy/presentation/academy_home_page.dart';
import 'package:halmex/features/academy/presentation/academy_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('modelos da Academy', () {
    test('parseia curso do catálogo e calcula rótulos', () {
      final course = AcademyCourse.fromMap({
        'id': 'course-1',
        'title': 'Curso teste',
        'slug': 'curso-teste',
        'level': 'intermediate',
        'price_cents': 9700,
        'is_free': false,
        'lessons_count': 3,
        'duration_seconds': 5400,
        'rating_average': 4.75,
        'rating_count': 12,
        'is_enrolled': true,
        'is_favorite': true,
      });
      expect(course.isPaid, isTrue);
      expect(course.levelLabel, 'Intermediário');
      expect(course.durationLabel, '1h 30min');
      expect(course.isEnrolled, isTrue);
      expect(course.isFavorite, isTrue);
    });

    test('parseia detalhe com módulos, aulas e progresso', () {
      final detail = AcademyCourseDetail.fromMap({
        'course': {
          'id': 'course-1',
          'title': 'Curso',
          'slug': 'curso',
          'is_free': true,
        },
        'has_access': true,
        'modules': [
          {
            'id': 'module-1',
            'course_id': 'course-1',
            'title': 'Módulo 1',
            'lessons': [
              {
                'id': 'lesson-1',
                'module_id': 'module-1',
                'course_id': 'course-1',
                'title': 'Aula 1',
                'is_free_preview': true,
                'progress': {
                  'position_seconds': 100,
                  'watched_seconds': 120,
                  'completed': true,
                },
                'materials': [
                  {
                    'id': 'mat-1',
                    'title': 'PDF',
                    'kind': 'pdf',
                    'requires_signed_url': true,
                  },
                ],
              },
            ],
          },
        ],
      });
      expect(detail.lessons, hasLength(1));
      expect(detail.completedLessons, 1);
      expect(detail.lessons.first.progress?.completed, isTrue);
      expect(detail.lessons.first.materials.first.requiresSignedUrl, isTrue);
    });

    test('carga horária formatada', () {
      expect(academyFormatWorkload(45), '45min');
      expect(academyFormatWorkload(90), '1h 30min');
      expect(academyFormatDuration(0), '—');
      expect(academyFormatDuration(3660), '1h 1min');
    });
  });

  group('repositório demo', () {
    test('catálogo, matrícula gratuita, progresso e certificado', () async {
      final repository = DemoAcademyRepository();
      final catalog = await repository.getCatalog(const AcademyCatalogQuery());
      expect(catalog.courses, hasLength(3));

      final freeCourses = await repository.getCatalog(
        const AcademyCatalogQuery(price: 'free'),
      );
      expect(freeCourses.courses, hasLength(2));

      final checkout = await repository.checkout('course-1');
      expect(checkout.alreadyEnrolled, isFalse);
      expect(checkout.demo, isFalse);

      final detail = await repository.getCourseDetail(
        'do-zero-ao-primeiro-lucro',
      );
      expect(detail.hasAccess, isTrue);
      for (final lesson in detail.lessons) {
        await repository.saveProgress(
          lessonId: lesson.id,
          positionSeconds: lesson.durationSeconds,
          watchedSeconds: lesson.durationSeconds,
          completed: true,
        );
      }

      final myCourses = await repository.getMyCourses();
      expect(myCourses.single.progressPercent, 100);
      expect(myCourses.single.isCompleted, isTrue);

      final certificate = await repository.issueCertificate('course-1');
      expect(certificate.code, startsWith('ACD-'));
      final verification = await repository.verifyCertificate(certificate.code);
      expect(verification.valid, isTrue);
      expect(verification.studentName, isNotNull);
    });

    test('curso pago usa checkout simulado', () async {
      final repository = DemoAcademyRepository();
      final checkout = await repository.checkout('course-2');
      expect(checkout.demo, isTrue);
      expect(checkout.order?['payment_mode'], 'simulation');
      final detail = await repository.getCourseDetail(
        'gestao-de-estoque-para-revenda',
      );
      expect(detail.hasAccess, isTrue);
    });

    test('quiz não expõe resposta correta antes do envio', () async {
      final repository = DemoAcademyRepository();
      final quiz = await repository.getQuiz('quiz-1');
      expect(quiz.questions, hasLength(2));
      expect(
        quiz.questions.first.options.map((option) => option.label),
        isNotEmpty,
      );

      final result = await repository.submitQuiz('quiz-1', {
        'q-1': 'q1-a',
        'q-2': 'q2-a',
      });
      expect(result.score, 100);
      expect(result.passed, isTrue);
    });
  });

  group('identidade visual', () {
    testWidgets('cards da Academy usam todos os temas globais', (tester) async {
      const course = AcademyCourse(
        id: 'course-1',
        title: 'Curso tema',
        slug: 'curso-tema',
        isFree: true,
        featured: true,
        lessonsCount: 2,
        durationSeconds: 900,
      );
      const certificate = AcademyCertificate(
        id: 'cert-1',
        code: 'ACD-0000-0001',
        studentName: 'Aluno Teste',
        courseTitle: 'Curso tema',
        workloadMinutes: 60,
      );

      for (final spec in AppThemeCatalog.all) {
        await tester.pumpWidget(
          MaterialApp(
            theme: spec.theme(Brightness.dark),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    AcademyCourseCard(course: course),
                    AcademyCertificateCard(
                      certificate: certificate,
                      compact: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: spec.name);
      }
    });
  });

  test('link público de verificação de certificado', () {
    final uri = publicCertificateUri(
      'ACD-1234-5678',
      base: Uri.parse('https://app.example.com/'),
    );
    expect(uri.toString(), contains('/#/certificado/ACD-1234-5678'));
  });

  testWidgets('home da Academy renderiza no modo demo', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppThemeCatalog.originalTheme.theme(Brightness.dark),
          home: const AcademyHomePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Academy'), findsWidgets);
    expect(find.text('Cursos em destaque'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
