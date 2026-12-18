import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/radar.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/section_label.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';

class MonitoringPage extends ConsumerWidget {
  const MonitoringPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final searches = ref.watch(searchesProvider).valueOrNull ?? const <RadarSearch>[];
    final opportunities = ref.watch(opportunitiesProvider).valueOrNull ?? [];
    final isMobile = Responsive.isMobile(context);

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(title: 'Visão Geral', subtitle: 'Monitoramento'),
          const SizedBox(height: AppTokens.space4),
          ResponsiveGrid(
            mobile: 2,
            tablet: 2,
            desktop: 4,
            children: [
              StatCard(
                label: 'Total de buscas',
                value: '${searches.length}',
                footer: 'Buscas cadastradas',
                icon: LucideIcons.search,
                compact: isMobile,
              ),
              StatCard(
                label: 'Buscas ativas',
                value: '${searches.where((e) => e.active).length}',
                footer: 'Monitorando',
                icon: LucideIcons.play,
                valueColor: context.palette.primary,
                compact: isMobile,
              ),
              StatCard(
                label: 'Buscas pausadas',
                value: '${searches.where((e) => !e.active).length}',
                footer: 'Pausadas',
                icon: LucideIcons.pause,
                compact: isMobile,
              ),
              StatCard(
                label: 'Oportunidades',
                value: '${opportunities.length}',
                footer: 'Achados no radar',
                icon: LucideIcons.sparkles,
                compact: isMobile,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space5),
          SectionLabel(label: 'Ações rápidas', icon: LucideIcons.zap),
          const SizedBox(height: AppTokens.space2),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth > 720;
              final items = [
                _QuickAction(
                  icon: LucideIcons.plus,
                  label: 'Nova busca',
                  onTap: () => context.go('/buscas-programadas/nova'),
                ),
                _QuickAction(
                  icon: LucideIcons.search,
                  label: 'Gerenciar',
                  onTap: () => context.go('/buscas-programadas'),
                ),
                _QuickAction(
                  icon: LucideIcons.helpCircle,
                  label: 'Como usar',
                  onTap: () => context.go('/como-usar'),
                ),
              ];
              if (wide) {
                return Row(
                  children: items
                      .map((item) => Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(right: item == items.last ? 0 : 10),
                              child: item,
                            ),
                          ))
                      .toList(),
                );
              }
              return Row(
                children: items
                    .map((item) => Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(right: item == items.last ? 0 : 8),
                            child: item,
                          ),
                        ))
                    .toList(),
              );
            },
          ),
          const SizedBox(height: AppTokens.space5),
          SectionLabel(
            label: 'Buscas recentes',
            icon: LucideIcons.search,
            trailing: TextButton(
              onPressed: () => context.go('/buscas-programadas'),
              child: const Text('Ver todas'),
            ),
          ),
          const SizedBox(height: AppTokens.space2),
          if (searches.isEmpty)
            AppCard(
              child: Padding(
                padding: const EdgeInsets.all(AppTokens.space6),
                child: Column(
                  children: [
                    Icon(
                      LucideIcons.radar,
                      size: 42,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 12),
                    Text('Nenhuma busca ainda', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      'Crie uma busca automática e receba os achados no celular.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    GradientButton(
                      label: 'Criar primeira busca',
                      icon: LucideIcons.plus,
                      onPressed: () => context.go('/buscas-programadas/nova'),
                    ),
                  ],
                ),
              ),
            )
          else if (isMobile)
            Column(
              children: searches
                  .take(3)
                  .map((search) => Padding(
                        padding: const EdgeInsets.only(bottom: AppTokens.space3),
                        child: _SearchCard(search: search),
                      ))
                  .toList(),
            )
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: searches
                    .take(4)
                    .map((search) => _SearchRow(search: search))
                    .toList(),
              ),
            ),
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      child: Column(
        children: [
          Icon(icon, size: 20, color: context.palette.primary),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Sora',
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({required this.search});

  final RadarSearch search;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          _SourceIcon(source: search.source),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              search.name,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
            ),
          ),
          StatusBadge(
            label: search.active ? 'Ativa' : 'Pausada',
            tone: search.active ? BadgeTone.success : BadgeTone.neutral,
            compact: true,
          ),
          const SizedBox(width: 24),
          SizedBox(
            width: 100,
            child: Text(
              Formatters.currency(search.maxPriceCents),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          SizedBox(
            width: 150,
            child: Text(
              search.lastRunAt == null ? 'Nunca executada' : Formatters.dateTime(search.lastRunAt!),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton.icon(
            onPressed: () => context.go('/buscas-programadas/${search.id}/oportunidades'),
            icon: const Icon(LucideIcons.externalLink, size: 14),
            label: const Text('Ver oportunidades'),
          ),
        ],
      ),
    );
  }
}

class _SearchCard extends StatelessWidget {
  const _SearchCard({required this.search});

  final RadarSearch search;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _SourceIcon(source: search.source),
              const SizedBox(width: 10),
              Expanded(
                child: Text(search.name, style: Theme.of(context).textTheme.titleSmall),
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
                  'Valor máximo\n${Formatters.currency(search.maxPriceCents)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Expanded(
                child: Text(
                  "Última execução\n${search.lastRunAt == null ? '—' : Formatters.dateTime(search.lastRunAt!)}",
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => context.go('/buscas-programadas/${search.id}/oportunidades'),
            icon: const Icon(LucideIcons.externalLink, size: 14),
            label: const Text('Ver oportunidades'),
          ),
        ],
      ),
    );
  }
}

class _SourceIcon extends StatelessWidget {
  const _SourceIcon({required this.source});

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
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      ),
      child: Center(
        child: Text(
          source.label.characters.first,
          style: TextStyle(
            fontFamily: 'Sora',
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ),
    );
  }
}

