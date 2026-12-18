import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/academy.dart';
import '../../../core/providers/academy_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/image_url.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/section_label.dart';
import '../../../shared/widgets/status_badge.dart';
import 'academy_actions.dart';
import 'academy_widgets.dart';

class CourseDetailPage extends ConsumerWidget {
  const CourseDetailPage({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(academyCourseDetailProvider(slug));
    return detailAsync.when(
      loading: () =>
          const PageScaffold(child: Center(child: CircularProgressIndicator())),
      error: (error, _) => PageScaffold(
        child: EmptyState(
          icon: LucideIcons.alertTriangle,
          title: 'Curso indisponível',
          message: error.toString(),
          actionLabel: 'Voltar ao catálogo',
          onAction: () => context.go('/cursos/catalogo'),
        ),
      ),
      data: (detail) => _CourseDetailView(detail: detail, slug: slug),
    );
  }
}

class _CourseDetailView extends ConsumerWidget {
  const _CourseDetailView({required this.detail, required this.slug});

  final AcademyCourseDetail detail;
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = detail.course;
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: course.title,
            subtitle: course.categoryName,
            breadcrumb: TextButton.icon(
              onPressed: () => context.go('/cursos/catalogo'),
              icon: const Icon(LucideIcons.arrowLeft, size: 16),
              label: const Text('Catálogo'),
            ),
            actions: [
              OutlinedButton.icon(
                onPressed: () => academyToggleFavorite(context, ref, course),
                icon: Icon(
                  course.isFavorite ? LucideIcons.heart : LucideIcons.heart,
                  size: 16,
                  color: course.isFavorite ? context.palette.danger : null,
                ),
                label: Text(course.isFavorite ? 'Favoritado' : 'Favoritar'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 920;
              final main = _MainContent(detail: detail, slug: slug);
              final side = _EnrollmentPanel(detail: detail);
              if (!wide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Hero(detail: detail),
                    const SizedBox(height: AppTokens.space4),
                    side,
                    const SizedBox(height: AppTokens.space5),
                    main,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Hero(detail: detail),
                  const SizedBox(height: AppTokens.space5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: main),
                      const SizedBox(width: AppTokens.space5),
                      SizedBox(width: 350, child: side),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.detail});

  final AcademyCourseDetail detail;

  @override
  Widget build(BuildContext context) {
    final course = detail.course;
    final hasAvatar = course.instructorAvatarUrl?.trim().isNotEmpty ?? false;
    return AppCard(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 720;
          final cover = SizedBox(
            width: wide ? 420 : double.infinity,
            child: AcademyCover(
              url: course.coverUrl,
              borderRadius: wide
                  ? const BorderRadius.horizontal(
                      left: Radius.circular(AppTokens.radiusMd),
                    )
                  : const BorderRadius.vertical(
                      top: Radius.circular(AppTokens.radiusMd),
                    ),
              overlay: Positioned(
                left: 12,
                top: 12,
                child: Wrap(
                  spacing: 6,
                  children: [
                    StatusBadge(
                      label: course.isFree
                          ? 'GRÁTIS'
                          : Formatters.currency(course.priceCents),
                      tone: course.isFree ? BadgeTone.success : BadgeTone.info,
                      compact: true,
                    ),
                    if (course.featured)
                      const StatusBadge(
                        label: 'DESTAQUE',
                        tone: BadgeTone.warning,
                        compact: true,
                        icon: LucideIcons.sparkles,
                      ),
                  ],
                ),
              ),
            ),
          );
          final info = Padding(
            padding: const EdgeInsets.all(AppTokens.space5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (course.categoryName != null)
                      StatusBadge(
                        label: course.categoryName!,
                        tone: BadgeTone.neutral,
                        compact: true,
                      ),
                    StatusBadge(
                      label: academyLevelLabel(course.level),
                      tone: BadgeTone.info,
                      compact: true,
                    ),
                    if (course.certificateEnabled)
                      const StatusBadge(
                        label: 'CERTIFICADO',
                        tone: BadgeTone.success,
                        compact: true,
                        icon: LucideIcons.award,
                      ),
                  ],
                ),
                const SizedBox(height: AppTokens.space3),
                Text(
                  course.title,
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                if (course.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    course.subtitle,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: AppTokens.space4),
                Wrap(
                  spacing: 18,
                  runSpacing: 10,
                  children: [
                    _Stat(
                      icon: LucideIcons.star,
                      label:
                          '${course.ratingAverage.toStringAsFixed(1)} (${course.ratingCount})',
                    ),
                    _Stat(
                      icon: LucideIcons.users,
                      label: '${course.studentsCount} alunos',
                    ),
                    _Stat(
                      icon: LucideIcons.bookOpen,
                      label: '${course.lessonsCount} aulas',
                    ),
                    _Stat(icon: LucideIcons.clock, label: course.durationLabel),
                    _Stat(icon: LucideIcons.globe, label: course.language),
                  ],
                ),
                const SizedBox(height: AppTokens.space4),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: context.palette.primarySoft,
                      backgroundImage: !hasAvatar
                          ? null
                          : NetworkImage(
                              resolveImageUrl(course.instructorAvatarUrl),
                            ),
                      child: !hasAvatar
                          ? Text(
                              Formatters.initials(course.instructorName),
                              style: TextStyle(
                                fontFamily: 'Sora',
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: context.palette.primary,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          course.instructorName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if ((detail.instructor?.title ?? '').isNotEmpty)
                          Text(
                            detail.instructor!.title,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          );
          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                cover,
                Expanded(child: info),
              ],
            );
          }
          return Column(children: [cover, info]);
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: palette.primary),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Sora',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: palette.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _MainContent extends ConsumerWidget {
  const _MainContent({required this.detail, required this.slug});

  final AcademyCourseDetail detail;
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = detail.course;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel(
                label: 'Sobre o curso',
                icon: LucideIcons.info,
              ),
              const SizedBox(height: AppTokens.space3),
              Text(
                course.description.isEmpty
                    ? 'A descrição deste curso será publicada em breve.'
                    : course.description,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(height: 1.6),
              ),
              if ((detail.instructor?.bio ?? '').isNotEmpty) ...[
                const SizedBox(height: AppTokens.space5),
                const SectionLabel(label: 'Instrutor', icon: LucideIcons.user),
                const SizedBox(height: AppTokens.space2),
                Text(
                  detail.instructor!.bio,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(height: 1.6),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space5),
        _Curriculum(detail: detail),
        const SizedBox(height: AppTokens.space5),
        _Reviews(detail: detail),
      ],
    );
  }
}

class _Curriculum extends ConsumerWidget {
  const _Curriculum({required this.detail});

  final AcademyCourseDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(
            label: 'Conteúdo programático',
            icon: LucideIcons.listVideo,
            trailing: Text(
              '${detail.modules.length} módulos · ${detail.lessons.length} aulas',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: AppTokens.space3),
          ...detail.modules.map(
            (module) => Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: true,
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(
                  bottom: AppTokens.space2,
                ),
                leading: Icon(
                  LucideIcons.layers,
                  size: 18,
                  color: palette.primary,
                ),
                title: Text(
                  module.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: Text(
                  '${module.lessons.length} aulas · '
                  '${academyFormatDuration(module.lessons.fold<int>(0, (sum, lesson) => sum + lesson.durationSeconds))}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                children: module.lessons
                    .map((lesson) => _LessonRow(detail: detail, lesson: lesson))
                    .toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({required this.detail, required this.lesson});

  final AcademyCourseDetail detail;
  final AcademyLesson lesson;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          onTap: () {
            if (lesson.isLocked) {
              AppSnackbar.info(context, 'Matricule-se para acessar esta aula.');
              return;
            }
            context.go(
              '/cursos/${detail.course.slug}/player?lesson=${lesson.id}',
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: palette.border)),
            ),
            child: Row(
              children: [
                Icon(
                  lesson.completed
                      ? LucideIcons.checkCircle2
                      : lesson.isLocked
                      ? LucideIcons.lock
                      : LucideIcons.playCircle,
                  size: 17,
                  color: lesson.completed
                      ? palette.success
                      : lesson.isLocked
                      ? palette.textMuted
                      : palette.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    lesson.title,
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: lesson.isLocked
                          ? palette.textMuted
                          : palette.textPrimary,
                    ),
                  ),
                ),
                if (lesson.isFreePreview)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: StatusBadge(
                      label: 'PRÉVIA',
                      tone: BadgeTone.info,
                      compact: true,
                    ),
                  ),
                Text(
                  lesson.durationLabel,
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 11,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Reviews extends ConsumerWidget {
  const _Reviews({required this.detail});

  final AcademyCourseDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(
            label: 'Avaliações',
            icon: LucideIcons.star,
            trailing: detail.enrollment == null
                ? null
                : TextButton.icon(
                    onPressed: () =>
                        _showReviewDialog(context, ref, detail.course),
                    icon: const Icon(LucideIcons.pencil, size: 14),
                    label: const Text('Avaliar curso'),
                  ),
          ),
          const SizedBox(height: AppTokens.space3),
          Row(
            children: [
              Text(
                detail.course.ratingAverage <= 0
                    ? '—'
                    : detail.course.ratingAverage
                          .toStringAsFixed(1)
                          .replaceAll('.', ','),
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 38,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AcademyRating(
                    rating: detail.course.ratingAverage,
                    count: detail.course.ratingCount,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${detail.course.ratingCount} avaliações',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space3),
          if (detail.reviews.isEmpty)
            Text(
              'Este curso ainda não tem avaliações publicadas.',
              style: Theme.of(context).textTheme.bodyMedium,
            )
          else
            ...detail.reviews
                .take(8)
                .map(
                  (review) => Padding(
                    padding: const EdgeInsets.only(bottom: AppTokens.space3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: palette.primarySoft,
                          child: Text(
                            Formatters.initials(review.userName),
                            style: TextStyle(
                              fontFamily: 'Sora',
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: palette.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      review.userName,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                  ),
                                  AcademyRating(
                                    rating: review.rating.toDouble(),
                                    compact: true,
                                  ),
                                ],
                              ),
                              if (review.comment.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  review.comment,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                              if (review.createdAt != null) ...[
                                const SizedBox(height: 3),
                                Text(
                                  Formatters.date(review.createdAt!),
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: palette.textMuted),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Future<void> _showReviewDialog(
    BuildContext context,
    WidgetRef ref,
    AcademyCourse course,
  ) async {
    var rating = 5;
    final comment = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Avaliar curso'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: List.generate(5, (index) {
                    final star = index + 1;
                    return IconButton(
                      onPressed: () => setState(() => rating = star),
                      icon: Icon(
                        LucideIcons.star,
                        color: star <= rating
                            ? context.palette.warning
                            : context.palette.textMuted,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: comment,
                  maxLines: 4,
                  maxLength: 600,
                  decoration: const InputDecoration(
                    labelText: 'Comentário (opcional)',
                    hintText: 'Conte como o curso ajudou você.',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Salvar avaliação'),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !context.mounted) {
      comment.dispose();
      return;
    }
    try {
      await ref
          .read(academyRepositoryProvider)
          .saveReview(
            courseId: course.id,
            rating: rating,
            comment: comment.text,
          );
      ref.invalidate(academyCourseDetailProvider(course.slug));
      if (context.mounted) {
        AppSnackbar.success(context, 'Avaliação salva. Obrigado!');
      }
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, error.toString());
    } finally {
      comment.dispose();
    }
  }
}

class _EnrollmentPanel extends ConsumerWidget {
  const _EnrollmentPanel({required this.detail});

  final AcademyCourseDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = detail.course;
    final enrollment = detail.enrollment;
    final firstLesson = detail.lessons
        .where((lesson) => !lesson.isLocked && lesson.hasVideo)
        .firstOrNull;
    final nextLessonId =
        enrollment?.nextLessonId ?? enrollment?.lastLessonId ?? firstLesson?.id;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (detail.hasAccess && enrollment != null) ...[
            Text(
              'SEU PROGRESSO',
              style: TextStyle(
                fontFamily: 'Sora',
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: context.palette.textMuted,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '${enrollment.progressPercent.round()}%',
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 40,
                fontWeight: FontWeight.w700,
                letterSpacing: -1,
                color: context.palette.primary,
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: enrollment.progress,
                minHeight: 7,
                backgroundColor: context.palette.border,
                valueColor: AlwaysStoppedAnimation<Color>(
                  context.palette.primary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${detail.completedLessons} de ${detail.lessons.length} aulas concluídas',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppTokens.space4),
            GradientButton(
              label: 'Continuar curso',
              icon: LucideIcons.play,
              expand: true,
              onPressed: nextLessonId == null
                  ? () => context.go('/cursos/${course.slug}/player')
                  : () => context.go(
                      '/cursos/${course.slug}/player?lesson=$nextLessonId',
                    ),
            ),
            if (enrollment.isCompleted &&
                detail.certificate == null &&
                course.certificateEnabled) ...[
              const SizedBox(height: AppTokens.space2),
              OutlinedButton.icon(
                onPressed: () => _issueCertificate(context, ref, course),
                icon: const Icon(LucideIcons.award, size: 16),
                label: const Text('Emitir certificado'),
              ),
            ],
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        course.isFree ? 'Acesso gratuito' : 'Investimento',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      AcademyPriceTag(course: course),
                    ],
                  ),
                ),
                if (course.certificateEnabled)
                  const StatusBadge(
                    label: 'CERTIFICADO',
                    tone: BadgeTone.success,
                    compact: true,
                    icon: LucideIcons.award,
                  ),
              ],
            ),
            const SizedBox(height: AppTokens.space3),
            Text(
              course.isFree
                  ? 'Matricule-se gratuitamente e comece agora.'
                  : detail.hasActivePlan
                  ? 'Compra única e não recorrente. O curso fica disponível enquanto seu plano HALMEX estiver ativo.'
                  : 'Ative ou renove seu plano HALMEX para comprar este curso. A compra é única e não recorrente.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppTokens.space4),
            if (!course.isFree && !detail.hasActivePlan)
              GradientButton(
                label: 'Ver meu plano',
                icon: LucideIcons.creditCard,
                expand: true,
                onPressed: () => context.go('/assinatura'),
              )
            else
              GradientButton(
                label: course.isFree
                    ? 'Matricular grátis'
                    : 'Comprar por ${Formatters.currency(course.priceCents)}',
                icon: course.isFree
                    ? LucideIcons.graduationCap
                    : LucideIcons.shoppingCart,
                expand: true,
                onPressed: course.isFree
                    ? () => _enrollFree(context, ref, course)
                    : () => context.go('/cursos/curso/${course.slug}/checkout'),
              ),
            if (enrollment != null &&
                !detail.hasAccess &&
                !course.isFree &&
                !detail.hasActivePlan) ...[
              const SizedBox(height: AppTokens.space3),
              Container(
                padding: const EdgeInsets.all(AppTokens.space3),
                decoration: BoxDecoration(
                  color: context.palette.warningSoft,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(
                    color: context.palette.warning.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  'Você já comprou este curso, mas o acesso está pausado porque seu plano está inativo.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
            if (firstLesson != null) ...[
              const SizedBox(height: AppTokens.space2),
              OutlinedButton.icon(
                onPressed: () => context.go(
                  '/cursos/${course.slug}/player?lesson=${firstLesson.id}',
                ),
                icon: const Icon(LucideIcons.playCircle, size: 16),
                label: const Text('Assistir prévia gratuita'),
              ),
            ],
          ],
          const SizedBox(height: AppTokens.space4),
          const Divider(),
          const SizedBox(height: AppTokens.space3),
          _PanelItem(
            icon: LucideIcons.bookOpen,
            label:
                '${course.lessonsCount} aulas em ${course.modulesCount} módulos',
          ),
          _PanelItem(
            icon: LucideIcons.clock,
            label:
                'Carga horária: ${academyFormatWorkload(course.workloadMinutes)}',
          ),
          _PanelItem(
            icon: LucideIcons.globe,
            label: 'Idioma: ${course.language}',
          ),
          _PanelItem(
            icon: LucideIcons.shieldCheck,
            label: course.certificateEnabled
                ? 'Certificado incluído'
                : 'Sem certificado',
          ),
          _PanelItem(
            icon: LucideIcons.smartphone,
            label: 'Assista no celular ou computador',
          ),
        ],
      ),
    );
  }

  Future<void> _enrollFree(
    BuildContext context,
    WidgetRef ref,
    AcademyCourse course,
  ) async {
    try {
      final result = await ref
          .read(academyRepositoryProvider)
          .checkout(course.id);
      academyRefreshStudentData(ref, slug: course.slug);
      if (!context.mounted) return;
      AppSnackbar.success(context, 'Matrícula realizada. Bom curso!');
      final lessonId =
          result.enrollment.nextLessonId ??
          detail.lessons.where((lesson) => lesson.hasVideo).firstOrNull?.id;
      context.go(
        '/cursos/${course.slug}/player${lessonId == null ? '' : '?lesson=$lessonId'}',
      );
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, error.toString());
    }
  }

  Future<void> _issueCertificate(
    BuildContext context,
    WidgetRef ref,
    AcademyCourse course,
  ) async {
    try {
      await ref.read(academyRepositoryProvider).issueCertificate(course.id);
      academyRefreshStudentData(ref, slug: course.slug);
      if (context.mounted) {
        AppSnackbar.success(context, 'Certificado emitido!');
        context.go('/cursos/certificados');
      }
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, error.toString());
    }
  }
}

class _PanelItem extends StatelessWidget {
  const _PanelItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 15, color: context.palette.primary),
          const SizedBox(width: 9),
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
