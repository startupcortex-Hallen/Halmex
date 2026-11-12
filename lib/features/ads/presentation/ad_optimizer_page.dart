import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/ad_generation.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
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

class AdOptimizerPage extends ConsumerStatefulWidget {
  const AdOptimizerPage({super.key});

  @override
  ConsumerState<AdOptimizerPage> createState() => _AdOptimizerPageState();
}

class _AdOptimizerPageState extends ConsumerState<AdOptimizerPage> {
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
    final generations = ref.watch(adGenerationsProvider).valueOrNull ?? const <AdGeneration>[];
    final filtered = generations.where((generation) {
      final normalized = _search.trim().toLowerCase();
      final matchesSearch = normalized.isEmpty ||
          generation.product.toLowerCase().contains(normalized) ||
          generation.content.toLowerCase().contains(normalized);
      return matchesSearch;
    }).toList();

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Otimizar anúncio',
            subtitle: 'Gerações salvas',
            actions: [
              GradientButton(
                label: 'Nova otimização',
                icon: LucideIcons.plus,
                onPressed: () => context.go('/anuncios/otimizar/novo'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          LayoutBuilder(
            builder: (context, constraints) {
              final search = SearchInput(
                controller: _searchController,
                hintText: 'Buscar geração...',
                onChanged: (value) => setState(() => _search = value),
                onClear: () => setState(() => _search = ''),
              );
              final filters = Row(
                children: [
                  ('all', 'Todas'),
                  ('completed', 'Concluídas'),
                  ('draft', 'Rascunhos'),
                ]
                    .map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterPill(
                          label: entry.$2,
                          selected: _filter == entry.$1,
                          onTap: () => setState(() => _filter = entry.$1),
                        ),
                      ),
                    )
                    .toList(),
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
          Text(
            filtered.isEmpty ? 'Nenhuma geração' : '${filtered.length} geração(ões)',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppTokens.space2),
          if (filtered.isEmpty)
            AppCard(
              child: EmptyState(
                icon: LucideIcons.wand2,
                title: 'Nenhuma geração salva',
                message: 'Finalize sua primeira otimização para começar o histórico.',
                actionLabel: 'Nova otimização',
                onAction: () => context.go('/anuncios/otimizar/novo'),
              ),
            )
          else
            Column(
              children: filtered
                  .map((generation) => Padding(
                        padding: const EdgeInsets.only(bottom: AppTokens.space3),
                        child: _GenerationCard(generation: generation),
                      ))
                  .toList(),
            ),
        ],
      ),
    );
  }
}

class _GenerationCard extends ConsumerWidget {
  const _GenerationCard({required this.generation});

  final AdGeneration generation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: context.palette.primarySoft,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                ),
                child: Icon(LucideIcons.wand2, size: 18, color: context.palette.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(generation.product, style: Theme.of(context).textTheme.titleSmall),
                    Text(
                      '${generation.platform} · ${Formatters.dateTime(generation.createdAt)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copiar',
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: generation.content));
                  if (context.mounted) AppSnackbar.success(context, 'Texto copiado.');
                },
                icon: const Icon(LucideIcons.copy, size: 17),
              ),
              IconButton(
                tooltip: 'Excluir',
                onPressed: () async {
                  await ref.read(repositoryProvider).deleteAdGeneration(generation.id);
                  ref.invalidate(adGenerationsProvider);
                  if (context.mounted) AppSnackbar.success(context, 'Geração excluída.');
                },
                icon: const Icon(LucideIcons.trash2, size: 17),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
            ),
            child: Text(
              generation.content,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
