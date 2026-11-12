import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/academy.dart';
import '../../../core/providers/academy_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/filter_pill.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/section_label.dart';
import 'academy_actions.dart';
import 'academy_widgets.dart';

class AcademyHomePage extends ConsumerWidget {
  const AcademyHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(academyCategoriesProvider);
    final myCourses = ref.watch(academyMyCoursesProvider);
    final featured = ref.watch(academyFeaturedCoursesProvider);
    final free = ref.watch(academyFreeCoursesProvider);
    final paid = ref.watch(academyPaidCoursesProvider);

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Academy',
            subtitle: 'Aprenda, evolua e venda mais com a HALMEX.',
            actions: [
              OutlinedButton.icon(
                onPressed: () => context.go('/cursos/meus'),
                icon: const Icon(LucideIcons.playCircle, size: 16),
                label: const Text('Meus cursos'),
              ),
              FilledButton.icon(
                onPressed: () => context.go('/cursos/catalogo'),
                icon: const Icon(LucideIcons.search, size: 16),
                label: const Text('Explorar catálogo'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space5),
          _Hero(onExplore: () => context.go('/cursos/catalogo')),
          const SizedBox(height: AppTokens.space6),
          categories.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
            data: (items) {
              if (items.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionLabel(
                    label: 'Categorias',
                    icon: LucideIcons.layers,
                  ),
                  const SizedBox(height: AppTokens.space3),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: items
                        .map(
                          (category) => FilterPill(
                            label: category.name,
                            selected: false,
                            icon: LucideIcons.tag,
                            onTap: () {
                              ref
                                  .read(academyCatalogFilterProvider.notifier)
                                  .setCategory(category.slug);
                              context.go('/cursos/catalogo');
                            },
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: AppTokens.space6),
                ],
              );
            },
          ),
          myCourses.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
            data: (enrollments) {
              if (enrollments.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AcademySectionHeader(
                    title: 'Continue aprendendo',
                    subtitle: 'Retome de onde parou.',
                    icon: LucideIcons.playCircle,
                    actionLabel: 'Ver todos',
                    onAction: () => context.go('/cursos/meus'),
                  ),
                  const SizedBox(height: AppTokens.space3),
                  ResponsiveGrid(
                    mobile: 1,
                    tablet: 2,
                    desktop: 3,
                    children: enrollments
                        .take(3)
                        .map(
                          (enrollment) => AcademyCourseCard(
                            course: enrollment.course!,
                            progress: enrollment.progress,
                            onTap: () => context.go(
                              '/cursos/${enrollment.course!.slug}/player'
                              '${enrollment.nextLessonId == null ? '' : '?lesson=${enrollment.nextLessonId}'}',
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: AppTokens.space6),
                ],
              );
            },
          ),
          _CourseSection(
            title: 'Cursos em destaque',
            subtitle: 'Selecionados para acelerar seus resultados.',
            icon: LucideIcons.sparkles,
            courses: featured,
            emptyMessage: 'Nenhum curso em destaque por enquanto.',
            onFavorite: (course) => academyToggleFavorite(context, ref, course),
          ),
          _CourseSection(
            title: 'Cursos gratuitos',
            subtitle: 'Comece agora, sem pagar nada.',
            icon: LucideIcons.gift,
            courses: free,
            emptyMessage: 'Nenhum curso gratuito publicado.',
            onFavorite: (course) => academyToggleFavorite(context, ref, course),
          ),
          _CourseSection(
            title: 'Cursos pagos',
            subtitle: 'Aprofunde-se com conteúdo completo.',
            icon: LucideIcons.award,
            courses: paid,
            emptyMessage: 'Nenhum curso pago publicado.',
            onFavorite: (course) => academyToggleFavorite(context, ref, course),
          ),
        ],
      ),
    );
  }
}

class _CourseSection extends StatelessWidget {
  const _CourseSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.courses,
    required this.emptyMessage,
    required this.onFavorite,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final AsyncValue<List<AcademyCourse>> courses;
  final String emptyMessage;
  final ValueChanged<AcademyCourse> onFavorite;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AcademySectionHeader(title: title, subtitle: subtitle, icon: icon),
          const SizedBox(height: AppTokens.space3),
          courses.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space5),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(
              child: EmptyState(
                icon: LucideIcons.alertTriangle,
                title: 'Não foi possível carregar',
                message: error.toString(),
                compact: true,
              ),
            ),
            data: (items) {
              if (items.isEmpty) {
                return AppCard(
                  child: EmptyState(
                    icon: LucideIcons.bookOpen,
                    title: 'Em breve',
                    message: emptyMessage,
                    compact: true,
                  ),
                );
              }
              return ResponsiveGrid(
                mobile: 1,
                tablet: 2,
                desktop: 3,
                children: items
                    .map(
                      (course) => AcademyCourseCard(
                        course: course,
                        onTap: () => context.go('/cursos/curso/${course.slug}'),
                        onFavorite: () => onFavorite(course),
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
}

class _Hero extends StatelessWidget {
  const _Hero({required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppTokens.space6),
        decoration: BoxDecoration(gradient: palette.primaryGradient),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -40,
              child: Icon(
                LucideIcons.graduationCap,
                size: 220,
                color: palette.onPrimary.withValues(alpha: 0.10),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: palette.onPrimary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: palette.onPrimary.withValues(alpha: 0.24),
                    ),
                  ),
                  child: Text(
                    'HALMEX ACADEMY',
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                      color: palette.onPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: AppTokens.space4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Text(
                    'Conhecimento que aumenta sua margem.',
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: Responsive.isMobile(context) ? 24 : 32,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      letterSpacing: -0.8,
                      color: palette.onPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: AppTokens.space3),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Text(
                    'Cursos práticos de revenda, gestão, precificação, fotografia e vendas. '
                    'Aprenda no seu ritmo, acompanhe o progresso e conquiste certificados.',
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 13,
                      height: 1.5,
                      color: palette.onPrimary.withValues(alpha: 0.88),
                    ),
                  ),
                ),
                const SizedBox(height: AppTokens.space5),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    Container(
                      height: AppTokens.touchButton,
                      decoration: BoxDecoration(
                        color: palette.onPrimary,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusSm,
                          ),
                          onTap: onExplore,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.search,
                                  size: 17,
                                  color: palette.primary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Explorar catálogo',
                                  style: TextStyle(
                                    fontFamily: 'Sora',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: palette.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/cursos/meus'),
                      icon: Icon(
                        LucideIcons.playCircle,
                        size: 17,
                        color: palette.onPrimary,
                      ),
                      label: Text(
                        'Meus cursos',
                        style: TextStyle(
                          color: palette.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: palette.onPrimary.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
