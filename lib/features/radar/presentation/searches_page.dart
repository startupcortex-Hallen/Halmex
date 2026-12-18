import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/radar.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/filter_pill.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/search_input.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';

class SearchesPage extends ConsumerStatefulWidget {
  const SearchesPage({super.key});

  @override
  ConsumerState<SearchesPage> createState() => _SearchesPageState();
}

class _SearchesPageState extends ConsumerState<SearchesPage> {
  final _searchController = TextEditingController();
  String _filter = 'all';
  String _search = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searchesAsync = ref.watch(searchesProvider);
    final runningSearches = ref.watch(runningSearchesProvider);
    final isMobile = Responsive.isMobile(context);
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Buscas Programadas',
            actions: [
              GradientButton(
                label: 'Nova busca',
                icon: LucideIcons.plus,
                onPressed: () => context.go('/buscas-programadas/nova'),
              ),
            ],
          ),
          if (runningSearches.isNotEmpty) ...[
            const SizedBox(height: AppTokens.space3),
            AppCard(
              child: Row(
                children: const [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Expanded(child: Text('Varrendo fontes conectadas...')),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppTokens.space4),
          searchesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(child: Text('Erro ao carregar buscas: $error')),
            data: (searches) {
              final filtered = searches.where((search) {
                final normalized = _search.trim().toLowerCase();
                final matchesSearch = normalized.isEmpty ||
                    search.name.toLowerCase().contains(normalized) ||
                    search.term.toLowerCase().contains(normalized);
                final matchesFilter = switch (_filter) {
                  'active' => search.active,
                  'paused' => !search.active,
                  'running' => runningSearches.contains(search.id),
                  _ => true,
                };
                return matchesSearch && matchesFilter;
              }).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final search = SearchInput(
                        controller: _searchController,
                        hintText: 'Buscar por título...',
                        onChanged: (value) => setState(() => _search = value),
                        onClear: () => setState(() => _search = ''),
                      );
                      final filters = _Filters(
                        selected: _filter,
                        onSelect: (value) => setState(() => _filter = value),
                      );
                      if (constraints.maxWidth < 720) {
                        return Column(
                          children: [
                            search,
                            const SizedBox(height: AppTokens.space3),
                            Align(alignment: Alignment.centerLeft, child: filters),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: search),
                          const SizedBox(width: AppTokens.space3),
                          filters,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: AppTokens.space4),
                  ResponsiveGrid(
                    mobile: 2,
                    tablet: 2,
                    desktop: 4,
                    children: [
                      StatCard(
                        label: 'Total de buscas',
                        value: '${searches.length}',
                        footer: 'Cadastradas',
                        icon: LucideIcons.search,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Ativas',
                        value: '${searches.where((e) => e.active).length}',
                        footer: 'Monitorando',
                        icon: LucideIcons.play,
                        valueColor: context.palette.primary,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Pausadas',
                        value: '${searches.where((e) => !e.active).length}',
                        footer: 'Sem monitoramento',
                        icon: LucideIcons.pause,
                        compact: isMobile,
                      ),
                      StatCard(
                        label: 'Oportunidades',
                        value: '${searches.fold(0, (sum, e) => sum + e.opportunitiesCount)}',
                        footer: 'Achados acumulados',
                        icon: LucideIcons.sparkles,
                        compact: isMobile,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    filtered.isEmpty ? 'Nenhuma busca' : '${filtered.length} busca(s)',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppTokens.space2),
                  if (filtered.isEmpty)
                    AppCard(
                      child: EmptyState(
                        icon: LucideIcons.radar,
                        title: 'Nenhuma busca encontrada',
                        message: 'Crie uma busca para monitorar Enjoei, OLX, Facebook e Mercado Livre com dados reais.',
                        actionLabel: 'Nova busca',
                        onAction: () => context.go('/buscas-programadas/nova'),
                      ),
                    )
                  else if (isMobile)
                    Column(
                      children: filtered
                          .map((search) => Padding(
                                padding: const EdgeInsets.only(bottom: AppTokens.space3),
                                child: _SearchMobileCard(search: search),
                              ))
                          .toList(),
                    )
                  else
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: _SearchTable(searches: filtered),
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

class _Filters extends StatelessWidget {
  const _Filters({required this.selected, required this.onSelect});

  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    const filters = [
      ('all', 'Todas'),
      ('active', 'Ativas'),
      ('paused', 'Pausadas'),
      ('running', 'Executando'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters
            .map((entry) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterPill(
                    label: entry.$2,
                    selected: selected == entry.$1,
                    onTap: () => onSelect(entry.$1),
                  ),
                ))
            .toList(),
      ),
    );
  }
}

class _SearchTable extends ConsumerWidget {
  const _SearchTable({required this.searches});

  final List<RadarSearch> searches;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runningIds = ref.watch(runningSearchesProvider);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppTokens.radiusMd)),
          ),
          child: Row(
            children: [
              Expanded(flex: 3, child: _Header('BUSCA')),
              Expanded(flex: 2, child: _Header('STATUS')),
              Expanded(flex: 2, child: _Header('FREQUÊNCIA')),
              Expanded(flex: 2, child: _Header('VALOR MÁXIMO')),
              Expanded(flex: 3, child: _Header('ÚLTIMA EXECUÇÃO')),
              const SizedBox(width: 180, child: _Header('AÇÕES', align: TextAlign.right)),
            ],
          ),
        ),
        ...searches.map(
          (search) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      _SourceDot(source: search.source),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              search.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurface,
                                  ),
                            ),
                            Text(
                              search.city.isEmpty
                                  ? 'Toda a região'
                                  : '${search.city}/${search.state}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: StatusBadge(
                      label: search.active ? 'Ativa' : 'Pausada',
                      tone: search.active ? BadgeTone.success : BadgeTone.neutral,
                      compact: true,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    '${search.frequencyMinutes} min\n${search.runsAutomatically ? 'Automática' : 'Manual'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(Formatters.currency(search.maxPriceCents), style: Theme.of(context).textTheme.bodySmall),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    search.lastRunAt == null ? 'Nunca executada' : Formatters.dateTime(search.lastRunAt!),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (runningIds.contains(search.id))
                        const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      SizedBox(
                        height: 36,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: context.palette.primarySoft,
                            foregroundColor: context.palette.primary,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () => context.go('/buscas-programadas/${search.id}/oportunidades'),
                          icon: const Icon(LucideIcons.externalLink, size: 13),
                          label: const Text('Ver oportunidades'),
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Ações da busca',
                        icon: const Icon(LucideIcons.moreVertical, size: 18),
                        onSelected: (value) => _handleSearchAction(context, ref, search, value),
                        itemBuilder: (context) => [
                          const PopupMenuItem(value: 'run', child: Text('Executar agora')),
                          PopupMenuItem(
                            value: 'toggle',
                            child: Text(search.active ? 'Pausar' : 'Ativar'),
                          ),
                          const PopupMenuItem(value: 'edit', child: Text('Editar')),
                          const PopupMenuItem(value: 'delete', child: Text('Excluir')),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> _handleSearchAction(
  BuildContext context,
  WidgetRef ref,
  RadarSearch search,
  String value,
) async {
  switch (value) {
      case 'run':
        if (ref.read(runningSearchesProvider).contains(search.id)) {
          if (context.mounted) AppSnackbar.info(context, 'Esta busca já está em execução.');
          return;
        }
        ref.read(runningSearchesProvider.notifier).update((ids) => {...ids, search.id});
        try {
          if (context.mounted) {
            final label = search.source == MarketplaceSource.all ? 'fontes conectadas' : search.source.label;
            AppSnackbar.info(context, 'Varrendo $label em tempo real...');
          }
          final results = await ref.read(repositoryProvider).runSearch(
                storeId: search.storeId,
                searchId: search.id,
              );
          ref.invalidate(searchesProvider);
          ref.invalidate(opportunitiesProvider);
          ref.invalidate(notificationsProvider);
          final inserted = results.fold<int>(0, (sum, item) => sum + ((item['inserted'] as num?)?.toInt() ?? 0));
          final updated = results.fold<int>(0, (sum, item) => sum + ((item['updated'] as num?)?.toInt() ?? 0));
          final imported = results.fold<int>(0, (sum, item) => sum + ((item['imported'] as num?)?.toInt() ?? 0));
          final error = results.where((item) => item['error'] != null).map((item) => item['error']).join(' ');
          if (context.mounted) {
            if (error.isNotEmpty) {
              AppSnackbar.error(context, 'Radar parcial: $error');
            } else {
              AppSnackbar.success(
                context,
                '$inserted nova(s) e $updated atualizada(s) de $imported encontrada(s).',
              );
            }
          }
        } catch (error) {
          if (context.mounted) AppSnackbar.error(context, 'Erro no Radar: $error');
        } finally {
          ref.read(runningSearchesProvider.notifier).update((ids) => {...ids}..remove(search.id));
        }
    case 'toggle':
      await ref.read(repositoryProvider).toggleSearch(search.id, !search.active);
      ref.invalidate(searchesProvider);
      if (context.mounted) AppSnackbar.success(context, 'Busca atualizada.');
    case 'edit':
      context.go('/buscas-programadas/editar/${search.id}');
    case 'delete':
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'Excluir busca?',
        message: 'A busca “${search.name}” e suas oportunidades serão removidas.',
        confirmLabel: 'Excluir',
        destructive: true,
      );
      if (!confirmed) return;
      await ref.read(repositoryProvider).deleteSearch(search.id);
      ref.invalidate(searchesProvider);
      ref.invalidate(opportunitiesProvider);
      if (context.mounted) AppSnackbar.success(context, 'Busca excluída.');
  }
}

class _Header extends StatelessWidget {
  const _Header(this.label, {this.align = TextAlign.left});

  final String label;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      textAlign: align,
      style: TextStyle(
        fontFamily: 'Sora',
        fontSize: 9,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.1,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _SearchMobileCard extends ConsumerWidget {
  const _SearchMobileCard({required this.search});

  final RadarSearch search;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = ref.watch(runningSearchesProvider).contains(search.id);
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _SourceDot(source: search.source),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(search.name, style: Theme.of(context).textTheme.titleSmall),
                    Text(
                      search.city.isEmpty
                          ? 'Toda a região'
                          : '${search.city}/${search.state}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusBadge(
                label: search.active ? 'Ativa' : 'Pausada',
                tone: search.active ? BadgeTone.success : BadgeTone.neutral,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'STATUS\n${search.active ? 'Ativa' : 'Pausada'} · ${search.runsAutomatically ? 'Automática' : 'Manual'}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Expanded(
                child: Text(
                  'VALOR MÁXIMO\n${Formatters.currency(search.maxPriceCents)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'FREQUÊNCIA\nA cada ${search.frequencyMinutes} min',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          Text(
            'ÚLTIMA EXECUÇÃO\n${search.lastRunAt == null ? 'Nunca executada' : Formatters.dateTime(search.lastRunAt!)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.go('/buscas-programadas/${search.id}/oportunidades'),
                  icon: const Icon(LucideIcons.externalLink, size: 14),
                  label: const Text('Ver oportunidades'),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'Ações da busca',
                icon: const Icon(LucideIcons.moreVertical, size: 18),
                onSelected: (value) => _handleSearchAction(context, ref, search, value),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'run',
                    enabled: !running,
                    child: Text(running ? 'Executando...' : 'Executar agora'),
                  ),
                  PopupMenuItem(
                    value: 'toggle',
                    child: Text(search.active ? 'Pausar' : 'Ativar'),
                  ),
                  const PopupMenuItem(value: 'edit', child: Text('Editar')),
                  const PopupMenuItem(value: 'delete', child: Text('Excluir')),
                ],
              ),
            ],
          ),
          if (running) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(minHeight: 2),
            const SizedBox(height: 6),
            const Text('Varrendo fontes conectadas...'),
          ],
        ],
      ),
    );
  }
}

class _SourceDot extends StatelessWidget {
  const _SourceDot({required this.source});

  final MarketplaceSource source;

  @override
  Widget build(BuildContext context) {
    final color = switch (source) {
      MarketplaceSource.olx => const Color(0xFF7B2CBF),
      MarketplaceSource.facebook => const Color(0xFF1877F2),
      MarketplaceSource.mercadoLivre => const Color(0xFF3483FA),
      MarketplaceSource.enjoei => const Color(0xFFE91E63),
      MarketplaceSource.all => context.palette.primary,
    };
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      ),
      child: Center(
        child: Text(
          source.label.characters.first,
          style: TextStyle(
            fontFamily: 'Sora',
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ),
    );
  }
}
