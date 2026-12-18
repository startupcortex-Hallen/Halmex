import 'package:cached_network_image/cached_network_image.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/radar.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/image_url.dart';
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
  OpportunityStatus? _status;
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
    final searches =
        ref.watch(searchesProvider).valueOrNull ?? const <RadarSearch>[];
    final currentSearch = widget.searchId == null
        ? null
        : searches.where((search) => search.id == widget.searchId).firstOrNull;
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
            subtitle: currentSearch == null
                ? 'Monitoramento'
                : '${currentSearch.term} • ${currentSearch.city}/${currentSearch.state}',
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
            error: (error, _) =>
                AppCard(child: Text('Erro ao carregar oportunidades: $error')),
            data: (opportunities) {
              final filtered = _filter(
                opportunities,
                currentSearch?.term ?? '',
              );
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
                              onSelect: (value) =>
                                  setState(() => _source = value),
                            ),
                            const SizedBox(height: AppTokens.space3),
                            _SortFilters(
                              selected: _sort,
                              onSelect: (value) =>
                                  setState(() => _sort = value),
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
                                  onSelect: (value) =>
                                      setState(() => _source = value),
                                ),
                              ),
                              _SortFilters(
                                selected: _sort,
                                onSelect: (value) =>
                                    setState(() => _sort = value),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: AppTokens.space3),
                  _StatusFilters(
                    selected: _status,
                    onSelect: (value) => setState(() => _status = value),
                  ),
                  const SizedBox(height: AppTokens.space4),
                  if (filtered.isEmpty)
                    AppCard(
                      child: EmptyState(
                        icon: LucideIcons.radar,
                        title: 'Nenhuma oportunidade encontrada',
                        message:
                            'Ajuste os filtros ou crie uma nova busca programada.',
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
                        final width =
                            (constraints.maxWidth - (columns - 1) * 12) /
                            columns;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: filtered
                              .map(
                                (opportunity) => SizedBox(
                                  width: width,
                                  child: _OpportunityCard(
                                    opportunity: opportunity,
                                  ),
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

  List<Opportunity> _filter(List<Opportunity> opportunities, String term) {
    final normalized = _normalizeSearchText(_search);
    final matches = opportunities.where((opportunity) {
      if (widget.searchId != null && opportunity.searchId != widget.searchId)
        return false;
      if (_isAccessoryListing(opportunity.title, term)) return false;
      final matchesSource = _source == null || opportunity.source == _source;
      final matchesStatus = _status == null || opportunity.status == _status;
      final matchesSearch =
          normalized.isEmpty ||
          _normalizeSearchText(opportunity.title).contains(normalized) ||
          _normalizeSearchText(opportunity.location).contains(normalized);
      return matchesSource && matchesStatus && matchesSearch;
    }).toList();
    final filtered = _withGroupedAverages(matches);
    switch (_sort) {
      case 'recent':
        filtered.sort((a, b) => b.foundAt.compareTo(a.foundAt));
      case 'price':
        filtered.sort((a, b) => a.priceCents.compareTo(b.priceCents));
      default:
        filtered.sort((a, b) {
          final score = _relevanceScore(
            b,
            term,
          ).compareTo(_relevanceScore(a, term));
          if (score != 0) return score;
          return b.foundAt.compareTo(a.foundAt);
        });
    }
    return filtered;
  }

  int _relevanceScore(Opportunity opportunity, String term) {
    final normalizedTerm = _normalizeSearchText(term);
    final title = _normalizeSearchText(opportunity.title);
    var score = 0;
    if (normalizedTerm.isNotEmpty) {
      if (title.contains(normalizedTerm)) score += 100;
      final tokens = normalizedTerm
          .split(RegExp(r'[^a-z0-9]+'))
          .where((token) => token.length >= 3);
      for (final token in tokens) {
        if (title.contains(token)) score += 25;
      }
      if (score == 0) score -= 25;
    }
    score += opportunity.discountPercent.clamp(0, 30).round();
    return score;
  }
}

const _accessoryWords = [
  'capa',
  'capinha',
  'case',
  'pelicula',
  'flex',
  'conector',
  'carregador',
  'cabo',
  'fone',
  'headset',
  'bateria',
  'tela',
  'vidro',
  'suporte',
  'adaptador',
  'chip',
  'adesivo',
  'carcaca',
  'modulo',
  'placa',
  'teclado',
  'mouse',
  'controle',
  'joystick',
  'lente',
  'protetor',
];

const _deviceWords = [
  'iphone',
  'ipad',
  'macbook',
  'samsung',
  'galaxy',
  'xiaomi',
  'redmi',
  'poco',
  'motorola',
  'moto',
  'notebook',
  'playstation',
  'xbox',
  'nintendo',
  'airpods',
  'watch',
];

List<Opportunity> _withGroupedAverages(List<Opportunity> items) {
  if (items.isEmpty) return items;
  final groups = <String, List<int>>{};
  for (final item in items) {
    groups.putIfAbsent(_modelKey(item.title), () => []).add(item.priceCents);
  }
  return items.map((item) {
    final prices = groups[_modelKey(item.title)] ?? [item.priceCents];
    final average = (prices.reduce((a, b) => a + b) / prices.length).round();
    return item.copyWith(averagePriceCents: average);
  }).toList();
}

String _modelKey(String title) {
  final value = _normalizeSearchText(title);
  final iphone = RegExp(
    r'iphone\s+(\d{1,2})(?:\s+(pro\s+max|pro|plus|mini|max))?',
  ).firstMatch(value);
  if (iphone != null) {
    final variant = iphone.group(2);
    final suffix = variant == null
        ? ''
        : '-${variant.replaceAll(RegExp(r'\s+'), '-')}';
    return 'iphone-${iphone.group(1)}$suffix';
  }
  final galaxy = RegExp(
    r'galaxy\s+([a-z]\d{1,3}|s\d{1,2}|note\s?\d+|a\d{2,3})',
  ).firstMatch(value);
  if (galaxy != null) {
    return 'galaxy-${galaxy.group(1)!.replaceAll(RegExp(r'\s+'), '')}';
  }
  final xiaomi = RegExp(r'(redmi|poco|xiaomi)\s+([a-z0-9]+)').firstMatch(value);
  if (xiaomi != null) return '${xiaomi.group(1)}-${xiaomi.group(2)}';
  final moto = RegExp(r'moto\s+(?:g|e|z)[a-z0-9]*').firstMatch(value);
  if (moto != null) {
    return moto.group(0)!.replaceAll(RegExp(r'\s+'), '-');
  }
  final tokens = value
      .split(RegExp(r'[^a-z0-9]+'))
      .where((token) => token.length >= 3 && !_accessoryWords.contains(token))
      .take(3)
      .join('-');
  return tokens.isEmpty ? value : tokens;
}

bool _isAccessoryListing(String title, String term) {
  final normalizedTerm = _normalizeSearchText(term);
  final normalizedTitle = _normalizeSearchText(title);
  final searchIsAccessory = _accessoryWords.any(normalizedTerm.contains);
  if (searchIsAccessory) return false;
  final searchIsDevice = _deviceWords.any(normalizedTerm.contains);
  final titleHasAccessory = _accessoryWords.any(normalizedTitle.contains);
  if (searchIsDevice) return titleHasAccessory;
  if (normalizedTerm.isEmpty) {
    return titleHasAccessory && _deviceWords.any(normalizedTitle.contains);
  }
  return false;
}

String _normalizeSearchText(String value) {
  const accents = 'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ';
  const plain = 'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC';
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    final char = String.fromCharCode(rune);
    final index = accents.indexOf(char);
    buffer.write(index >= 0 ? plain[index] : char);
  }
  return buffer.toString().toLowerCase().trim();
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
          ...MarketplaceSource.values
              .where((source) => source != MarketplaceSource.all)
              .map(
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
    const options = [
      ('relevant', 'Mais relevantes'),
      ('recent', 'Mais recentes'),
      ('price', 'Menor valor'),
    ];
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

class _StatusFilters extends StatelessWidget {
  const _StatusFilters({required this.selected, required this.onSelect});

  final OpportunityStatus? selected;
  final ValueChanged<OpportunityStatus?> onSelect;

  @override
  Widget build(BuildContext context) {
    const options = <(OpportunityStatus?, String)>[
      (null, 'Todas'),
      (OpportunityStatus.newItem, 'Novas'),
      (OpportunityStatus.saved, 'Salvas'),
      (OpportunityStatus.discarded, 'Descartadas'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options
            .map(
              (entry) => Padding(
                padding: const EdgeInsets.only(right: 8),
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
    final hasImage = opportunity.imageUrl?.trim().isNotEmpty ?? false;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppTokens.radiusMd),
                ),
                child: AspectRatio(
                  aspectRatio: 1.65,
                  child: !hasImage
                      ? Container(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          child: Icon(
                            LucideIcons.smartphone,
                            size: 40,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        )
                      : CachedNetworkImage(
                          imageUrl: resolveImageUrl(opportunity.imageUrl),
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                          ),
                          errorWidget: (_, __, ___) => Container(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                            child: Icon(
                              LucideIcons.imageOff,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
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
                          color: context.palette.primary,
                        ),
                      ),
                    ),
                    StatusBadge(
                      label:
                          '${positive ? '−' : '+'}${discount.abs().toStringAsFixed(0)}%',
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
                      tooltip: opportunity.status == OpportunityStatus.saved
                          ? 'Remover dos salvos'
                          : 'Salvar',
                      onPressed: () => _setStatus(
                        context,
                        ref,
                        opportunity.status == OpportunityStatus.saved
                            ? OpportunityStatus.newItem
                            : OpportunityStatus.saved,
                      ),
                      icon: Icon(
                        LucideIcons.bookmark,
                        size: 17,
                        color: opportunity.status == OpportunityStatus.saved
                            ? context.palette.primary
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    IconButton(
                      tooltip: opportunity.status == OpportunityStatus.discarded
                          ? 'Reabrir'
                          : 'Descartar',
                      onPressed: () => _setStatus(
                        context,
                        ref,
                        opportunity.status == OpportunityStatus.discarded
                            ? OpportunityStatus.newItem
                            : OpportunityStatus.discarded,
                      ),
                      icon: Icon(
                        opportunity.status == OpportunityStatus.discarded
                            ? LucideIcons.rotateCcw
                            : LucideIcons.thumbsDown,
                        size: 17,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Importar para o estoque',
                      onPressed: () => _importOpportunity(context, ref),
                      icon: const Icon(LucideIcons.packagePlus, size: 18),
                    ),
                    SizedBox(
                      height: 38,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: context.palette.primarySoft,
                          foregroundColor: context.palette.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () async {
                          final uri = Uri.tryParse(opportunity.url);
                          if (uri == null) return;
                          if (!await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          )) {
                            if (context.mounted) {
                              AppSnackbar.error(
                                context,
                                'Não foi possível abrir o anúncio.',
                              );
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

  Future<void> _importOpportunity(BuildContext context, WidgetRef ref) async {
    final costController = TextEditingController(text: '0,00');
    final priceController = TextEditingController(
      text: Formatters.centsToInput(opportunity.priceCents),
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Importar para o estoque'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              opportunity.title,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: costController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Custo de compra (R\$)',
                prefixText: 'R\$ ',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Preço de venda (R\$)',
                prefixText: 'R\$ ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Importar'),
          ),
        ],
      ),
    );
    final cost = Formatters.parseCurrencyToCents(costController.text);
    final price = Formatters.parseCurrencyToCents(priceController.text);
    costController.dispose();
    priceController.dispose();
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(repositoryProvider)
          .importOpportunityAsProduct(
            opportunity.id,
            costCents: cost,
            priceCents: price,
          );
      ref.invalidate(productsProvider);
      ref.invalidate(opportunitiesProvider);
      ref.invalidate(dashboardProvider);
      if (context.mounted)
        AppSnackbar.success(context, 'Oportunidade importada para o estoque.');
    } catch (error) {
      if (context.mounted)
        AppSnackbar.error(context, 'Erro ao importar: $error');
    }
  }

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref,
    OpportunityStatus status,
  ) async {
    await ref
        .read(repositoryProvider)
        .updateOpportunityStatus(opportunity.id, status);
    ref.invalidate(opportunitiesProvider);
    if (context.mounted) {
      final message = switch (status) {
        OpportunityStatus.saved => 'Oportunidade salva.',
        OpportunityStatus.discarded => 'Oportunidade descartada.',
        OpportunityStatus.newItem => 'Oportunidade reaberta.',
        OpportunityStatus.contacted => 'Oportunidade marcada como contatada.',
      };
      AppSnackbar.success(context, message);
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
      MarketplaceSource.mercadoLivre => const Color(0xFF3483FA),
      MarketplaceSource.enjoei => const Color(0xFFE91E63),
      MarketplaceSource.all => context.palette.primary,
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
