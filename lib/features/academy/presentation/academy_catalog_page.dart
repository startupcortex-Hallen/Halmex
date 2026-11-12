import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/providers/academy_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/filter_pill.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/responsive.dart';
import 'academy_actions.dart';
import 'academy_widgets.dart';

class AcademyCatalogPage extends ConsumerStatefulWidget {
  const AcademyCatalogPage({super.key});

  @override
  ConsumerState<AcademyCatalogPage> createState() => _AcademyCatalogPageState();
}

class _AcademyCatalogPageState extends ConsumerState<AcademyCatalogPage> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    final filters = ref.read(academyCatalogFilterProvider);
    _searchController.text = filters.search;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(academyCatalogFilterProvider.notifier).setSearch(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final filters = ref.watch(academyCatalogFilterProvider);
    final categories = ref.watch(academyCategoriesProvider);
    final catalog = ref.watch(academyCatalogProvider);

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Catálogo de cursos',
            subtitle: 'Encontre o próximo passo da sua evolução.',
            actions: [
              OutlinedButton.icon(
                onPressed: () {
                  ref.read(academyCatalogFilterProvider.notifier).reset();
                  _searchController.clear();
                },
                icon: const Icon(LucideIcons.rotateCcw, size: 16),
                label: const Text('Limpar filtros'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          TextField(
            controller: _searchController,
            onChanged: _onSearch,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Buscar por curso, tema ou instrutor...',
              prefixIcon: const Icon(LucideIcons.search, size: 18),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpar busca',
                      onPressed: () {
                        _searchController.clear();
                        _onSearch('');
                      },
                      icon: const Icon(LucideIcons.x, size: 16),
                    ),
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          categories.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
            data: (items) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterPill(
                        label: 'Todas as categorias',
                        selected: (filters.categorySlug ?? '').isEmpty,
                        onTap: () => ref
                            .read(academyCatalogFilterProvider.notifier)
                            .setCategory(null),
                      ),
                    ),
                    ...items.map(
                      (category) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterPill(
                          label: category.name,
                          selected: filters.categorySlug == category.slug,
                          onTap: () => ref
                              .read(academyCatalogFilterProvider.notifier)
                              .setCategory(category.slug),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppTokens.space3),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filter(
                  label: 'Todos',
                  selected: filters.price == 'all',
                  onTap: () => ref
                      .read(academyCatalogFilterProvider.notifier)
                      .setPrice('all'),
                ),
                _filter(
                  label: 'Gratuitos',
                  icon: LucideIcons.gift,
                  selected: filters.price == 'free',
                  onTap: () => ref
                      .read(academyCatalogFilterProvider.notifier)
                      .setPrice('free'),
                ),
                _filter(
                  label: 'Pagos',
                  icon: LucideIcons.creditCard,
                  selected: filters.price == 'paid',
                  onTap: () => ref
                      .read(academyCatalogFilterProvider.notifier)
                      .setPrice('paid'),
                ),
                _filter(
                  label: 'Favoritos',
                  icon: LucideIcons.heart,
                  selected: filters.favoritesOnly,
                  onTap: () => ref
                      .read(academyCatalogFilterProvider.notifier)
                      .toggleFavorites(),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 1,
                  height: 26,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                const SizedBox(width: 8),
                _filter(
                  label: 'Iniciante',
                  selected: filters.level == 'beginner',
                  onTap: () => ref
                      .read(academyCatalogFilterProvider.notifier)
                      .setLevel('beginner'),
                ),
                _filter(
                  label: 'Intermediário',
                  selected: filters.level == 'intermediate',
                  onTap: () => ref
                      .read(academyCatalogFilterProvider.notifier)
                      .setLevel('intermediate'),
                ),
                _filter(
                  label: 'Avançado',
                  selected: filters.level == 'advanced',
                  onTap: () => ref
                      .read(academyCatalogFilterProvider.notifier)
                      .setLevel('advanced'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          catalog.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => EmptyState(
              icon: LucideIcons.alertTriangle,
              title: 'Erro ao carregar catálogo',
              message: error.toString(),
              actionLabel: 'Tentar novamente',
              onAction: () => ref.invalidate(academyCatalogProvider),
            ),
            data: (result) {
              if (result.courses.isEmpty) {
                return EmptyState(
                  icon: LucideIcons.search,
                  title: 'Nenhum curso encontrado',
                  message:
                      'Ajuste a busca ou os filtros para ver outros cursos.',
                  actionLabel: 'Limpar filtros',
                  onAction: () {
                    ref.read(academyCatalogFilterProvider.notifier).reset();
                    _searchController.clear();
                  },
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${result.total} ${result.total == 1 ? 'curso encontrado' : 'cursos encontrados'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppTokens.space3),
                  ResponsiveGrid(
                    mobile: 1,
                    tablet: 2,
                    desktop: 3,
                    children: result.courses
                        .map(
                          (course) => AcademyCourseCard(
                            course: course,
                            onTap: () =>
                                context.go('/cursos/curso/${course.slug}'),
                            onFavorite: () =>
                                academyToggleFavorite(context, ref, course),
                          ),
                        )
                        .toList(),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _filter({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterPill(
        label: label,
        selected: selected,
        icon: icon,
        onTap: onTap,
      ),
    );
  }
}
