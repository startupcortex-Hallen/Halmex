import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/radar.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/filter_pill.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/search_input.dart';
import '../../../shared/widgets/status_badge.dart';

class OpportunitiesPage extends ConsumerStatefulWidget {
  const OpportunitiesPage({super.key, required this.best, this.searchId});

  final bool best;
  final String? searchId;

  @override
  ConsumerState<OpportunitiesPage> createState() => _OpportunitiesPageState();
}

class _OpportunitiesPageState extends ConsumerState<OpportunitiesPage> {
  final _searchController = TextEditingController();
  MarketplaceSource? _source;
  String _sort = 'relevant';
  String _search = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final opportunitiesAsync = ref.watch(opportunitiesProvider);
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: widget.searchId != null
                ? 'Oportunidades da busca'
                : widget.best
                    ? 'Melhores Oportunidades'
                    : 'Últimas Oportunidades',
            subtitle: 'Monitoramento',
            actions: [
              GradientButton(
                label: 'Nova busca',
                icon: LucideIcons.plus,
                onPressed: () => context.go('/buscas-programadas/nova'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          opportunitiesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(child: Text('Erro ao carregar oportunidades: $error')),
            data: (opportunities) {
              final filtered = _filter(opportunities);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final search = SearchInput(
                        controller: _searchController,
                        hintText: 'Buscar por título, localização ou nome',
                        onChanged: (value) => setState(() => _search = value),
                        onClear: () => setState(() => _search = ''),
                      );
                      if (constraints.maxWidth < 720) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            search,
                            const SizedBox(height: AppTokens.space3),
                            _SourceFilters(
                              selected: _source,
                              onSelect: (value) => setState(() => _source = value),
                            ),
                            const SizedBox(height: AppTokens.space3),
                            _SortFilters(
                              selected: _sort,
                              onSelect: (value) => setState(() => _sort = value),
                            ),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          Row(
                            children: [
                              Expanded(child: search),
                              const SizedBox(width: 16),
                              Text(
                                '${filtered.length} oportunidade${filtered.length == 1 ? '' : 's'}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.space3),
                          Row(
                            children: [
                              Expanded(
                                child: _SourceFilters(
                                  selected: _source,
                                  onSelect: (value) => setState(() => _source = value),
                                ),
                              ),
                              _SortFilters(
                                selected: _sort,
                                onSelect: (value) => setState(() => _sort = value),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: AppTokens.space4),
                  if (filtered.isEmpty)
                    AppCard(
                      child: EmptyState(
                        icon: LucideIcons.radar,
                        title: 'Nenhuma oportunidade encontrada',
                        message: 'Ajuste os filtros ou crie uma nova busca programada.',
                        actionLabel: 'Nova busca',
                        onAction: () => context.go('/buscas-programadas/nova'),
                      ),
                    )
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 1200
                            ? 4
                            : constraints.maxWidth >= 900
                                ? 3
                                : constraints.maxWidth >= 600
                                    ? 2
                                    : 1;
                        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: filtered
                              .map(
                                (opportunity) => SizedBox(
                                  width: width,
                                  child: _OpportunityCard(opportunity: opportunity),
                                ),
                              )
                              .toList(),
                        );
                      },
                    ),
                  const SizedBox(height: AppTokens.space4),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  List<Opportunity> _filter(List<Opportunity> opportunities) {
    final normalized = _search.trim().toLowerCase();
    final filtered = opportunities.where((opportunity) {
      if (widget.searchId != null && opportunity.searchId != widget.searchId) return false;
      final matchesSource = _source == null || opportunity.source == _source;
      final matchesSearch = normalized.isEmpty ||
          opportunity.title.toLowerCase().contains(normalized) ||
          opportunity.location.toLowerCase().contains(normalized);
      return matchesSource && matchesSearch;
    }).toList();
    switch (_sort) {
      case 'recent':
        filtered.sort((a, b) => b.foundAt.compareTo(a.foundAt));
      case 'price':
        filtered.sort((a, b) => a.priceCents.compareTo(b.priceCents));
      default:
        filtered.sort((a, b) => b.discountPercent.compareTo(a.discountPercent));
    }
    return filtered;
  }
}

class _SourceFilters extends StatelessWidget {
  const _SourceFilters({required this.selected, required this.onSelect});

  final MarketplaceSource? selected;
  final ValueChanged<MarketplaceSource?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterPill(
              label: 'Todos',
              selected: selected == null,
              onTap: () => onSelect(null),
            ),
          ),
          ...MarketplaceSource.values.map(
            (source) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterPill(
                label: source.label,
                selected: selected == source,
                onTap: () => onSelect(source),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SortFilters extends StatelessWidget {
  const _SortFilters({required this.selected, required this.onSelect});

  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    const options = [('relevant', 'Mais relevantes'), ('recent', 'Mais recentes'), ('price', 'Menor valor')];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options
            .map(
              (entry) => Padding(
                padding: const EdgeInsets.only(left: 8),
                child: FilterPill(
                  label: entry.$2,
                  selected: selected == entry.$1,
                  onTap: () => onSelect(entry.$1),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _OpportunityCard extends ConsumerWidget {
  const _OpportunityCard({required this.opportunity});

  final Opportunity opportunity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final discount = opportunity.discountPercent;
    final positive = discount >= 0;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppTokens.radiusMd)),
                child: AspectRatio(
                  aspectRatio: 1.65,
                  child: opportunity.imageUrl == null
                      ? Container(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          child: Icon(
                            LucideIcons.smartphone,
                            size: 40,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        )
                      : CachedNetworkImage(
                          imageUrl: opportunity.imageUrl!,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          ),
                          errorWidget: (_, __, ___) => Container(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                            child: Icon(
                              LucideIcons.imageOff,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: _SourceBadge(source: opportunity.source),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  opportunity.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        Formatters.currency(opportunity.priceCents),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontFamily: 'Outfit',
                              color: AppColors.primary,
                            ),
                      ),
                    ),
                    StatusBadge(
                      label: '${positive ? '−' : '+'}${discount.abs().toStringAsFixed(0)}%',
                      tone: positive ? BadgeTone.success : BadgeTone.warning,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Média: ${Formatters.currency(opportunity.averagePriceCents)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      LucideIcons.mapPin,
                      size: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        opportunity.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      LucideIcons.clock,
                      size: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _relativeTime(opportunity.foundAt),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Salvar',
                      onPressed: () => _setStatus(context, ref, OpportunityStatus.saved),
                      icon: Icon(
                        opportunity.status == OpportunityStatus.saved
                            ? LucideIcons.bookmark
                            : LucideIcons.bookmark,
                        size: 17,
                        color: opportunity.status == OpportunityStatus.saved
                            ? AppColors.primary
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Descartar',
                      onPressed: () => _setStatus(context, ref, OpportunityStatus.discarded),
                      icon: const Icon(LucideIcons.thumbsDown, size: 17),
                    ),
                    const Spacer(),
                    SizedBox(
                      height: 38,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primarySoft,
                          foregroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () async {
                          final uri = Uri.tryParse(opportunity.url);
                          if (uri == null) return;
                          if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
                            if (context.mounted) {
                              AppSnackbar.error(context, 'Não foi possível abrir o anúncio.');
                            }
                          }
                        },
                        icon: const Icon(LucideIcons.externalLink, size: 14),
                        label: const Text('Ver anúncio'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref,
    OpportunityStatus status,
  ) async {
    await ref.read(repositoryProvider).updateOpportunityStatus(opportunity.id, status);
    ref.invalidate(opportunitiesProvider);
    if (context.mounted) {
      AppSnackbar.success(
        context,
        status == OpportunityStatus.saved ? 'Oportunidade salva.' : 'Oportunidade descartada.',
      );
    }
  }

  String _relativeTime(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 60) return 'Há ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Há ${diff.inHours} h';
    return 'Há ${diff.inDays} d';
  }
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.source});

  final MarketplaceSource source;

  @override
  Widget build(BuildContext context) {
    final color = switch (source) {
      MarketplaceSource.olx => const Color(0xFF7B2CBF),
      MarketplaceSource.facebook => const Color(0xFF1877F2),
      MarketplaceSource.enjoei => const Color(0xFFE91E63),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            source.label,
            style: const TextStyle(
              fontFamily: 'Sora',
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
