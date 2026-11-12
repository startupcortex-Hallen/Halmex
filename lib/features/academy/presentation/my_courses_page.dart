import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/academy.dart';
import '../../../core/providers/academy_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/filter_pill.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/status_badge.dart';
import 'academy_widgets.dart';

class MyCoursesPage extends ConsumerStatefulWidget {
  const MyCoursesPage({super.key});

  @override
  ConsumerState<MyCoursesPage> createState() => _MyCoursesPageState();
}

class _MyCoursesPageState extends ConsumerState<MyCoursesPage> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final courses = ref.watch(academyMyCoursesProvider);
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Meus cursos',
            subtitle: 'Seu progresso e histórico de aprendizagem.',
            actions: [
              OutlinedButton.icon(
                onPressed: () => context.go('/cursos/certificados'),
                icon: const Icon(LucideIcons.award, size: 16),
                label: const Text('Certificados'),
              ),
              FilledButton.icon(
                onPressed: () => context.go('/cursos/catalogo'),
                icon: const Icon(LucideIcons.search, size: 16),
                label: const Text('Explorar catálogo'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _pill('Todos', 'all'),
                _pill('Em andamento', 'active'),
                _pill('Concluídos', 'completed'),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          courses.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => EmptyState(
              icon: LucideIcons.alertTriangle,
              title: 'Erro ao carregar seus cursos',
              message: error.toString(),
              actionLabel: 'Tentar novamente',
              onAction: () => ref.invalidate(academyMyCoursesProvider),
            ),
            data: (items) {
              final filtered = items.where((enrollment) {
                if (_filter == 'active') return !enrollment.isCompleted;
                if (_filter == 'completed') return enrollment.isCompleted;
                return true;
              }).toList();
              if (filtered.isEmpty) {
                return EmptyState(
                  icon: LucideIcons.graduationCap,
                  title: items.isEmpty
                      ? 'Você ainda não tem cursos'
                      : 'Nada por aqui',
                  message: items.isEmpty
                      ? 'Escolha um curso no catálogo para iniciar sua jornada.'
                      : 'Nenhum curso neste filtro. Experimente outra aba.',
                  actionLabel: items.isEmpty ? 'Ver catálogo' : null,
                  onAction: items.isEmpty
                      ? () => context.go('/cursos/catalogo')
                      : null,
                );
              }
              return ResponsiveGrid(
                mobile: 1,
                tablet: 2,
                desktop: 3,
                children: filtered
                    .map(
                      (enrollment) => _EnrollmentCard(
                        enrollment: enrollment,
                        onContinue: () {
                          final lessonId =
                              enrollment.nextLessonId ??
                              enrollment.lastLessonId;
                          context.go(
                            '/cursos/${enrollment.course!.slug}/player'
                            '${lessonId == null ? '' : '?lesson=$lessonId'}',
                          );
                        },
                        onDetails: () => context.go(
                          '/cursos/curso/${enrollment.course!.slug}',
                        ),
                        onCertificate:
                            enrollment.isCompleted &&
                                enrollment.certificate == null
                            ? () => _issueCertificate(enrollment)
                            : null,
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _pill(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterPill(
        label: label,
        selected: _filter == value,
        onTap: () => setState(() => _filter = value),
      ),
    );
  }

  Future<void> _issueCertificate(AcademyEnrollment enrollment) async {
    try {
      await ref
          .read(academyRepositoryProvider)
          .issueCertificate(enrollment.courseId);
      ref.invalidate(academyMyCoursesProvider);
      ref.invalidate(academyCertificatesProvider);
      if (!mounted) return;
      AppSnackbar.success(context, 'Certificado emitido!');
      context.go('/cursos/certificados');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
    }
  }
}

class _EnrollmentCard extends StatelessWidget {
  const _EnrollmentCard({
    required this.enrollment,
    required this.onContinue,
    required this.onDetails,
    this.onCertificate,
  });

  final AcademyEnrollment enrollment;
  final VoidCallback onContinue;
  final VoidCallback onDetails;
  final VoidCallback? onCertificate;

  @override
  Widget build(BuildContext context) {
    final course = enrollment.course!;
    return Column(
      children: [
        AcademyCourseCard(
          course: course,
          progress: enrollment.progress,
          onTap: onContinue,
        ),
        if (enrollment.updatedAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Última atividade: ${Formatters.dateTime(enrollment.updatedAt!)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            if (enrollment.isCompleted)
              const StatusBadge(
                label: 'CONCLUÍDO',
                tone: BadgeTone.success,
                compact: true,
                icon: LucideIcons.checkCircle2,
              )
            else
              StatusBadge(
                label: '${enrollment.progressPercent.round()}%',
                tone: BadgeTone.info,
                compact: true,
              ),
            const Spacer(),
            TextButton(onPressed: onDetails, child: const Text('Detalhes')),
            FilledButton.icon(
              onPressed: onContinue,
              icon: Icon(
                enrollment.isCompleted ? LucideIcons.award : LucideIcons.play,
                size: 14,
              ),
              label: Text(enrollment.isCompleted ? 'Revisar' : 'Continuar'),
            ),
          ],
        ),
        if (onCertificate != null) ...[
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: onCertificate,
            icon: const Icon(LucideIcons.award, size: 15),
            label: const Text('Emitir certificado'),
          ),
        ],
      ],
    );
  }
}
