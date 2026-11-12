import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';

class ImeiHistoryPage extends ConsumerWidget {
  const ImeiHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(imeiHistoryProvider);
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Histórico de consultas',
            subtitle: 'Um registro por aparelho — a data é da verificação mais recente',
            actions: [
              OutlinedButton.icon(
                onPressed: () => context.go('/ferramentas/validador-imei'),
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text('Nova consulta'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space5),
          historyAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => AppCard(child: Text('Erro ao carregar histórico: $error')),
            data: (items) {
              if (items.isEmpty) {
                return AppCard(
                  child: EmptyState(
                    icon: LucideIcons.history,
                    title: 'Nenhuma consulta ainda',
                    message: 'Cada IMEI aparece uma vez com a última vez que você consultou. Abra o validador para pesquisar de novo.',
                    actionLabel: 'Fazer uma consulta',
                    onAction: () => context.go('/ferramentas/validador-imei'),
                  ),
                );
              }
              return Column(
                children: items.map((item) {
                  final regular = item['regular'] as bool?;
                  final imei = item['imei'] as String? ?? '';
                  final result = item['result'] as String? ?? '';
                  final createdAt = DateTime.tryParse(item['created_at'] as String? ?? '');
                  final color = regular == true
                      ? context.palette.success
                      : regular == false
                          ? context.palette.danger
                          : context.palette.warning;
                  final softColor = regular == true
                      ? context.palette.successSoft
                      : regular == false
                          ? context.palette.dangerSoft
                          : context.palette.warningSoft;
                  final icon = regular == true
                      ? LucideIcons.checkCircle2
                      : regular == false
                          ? LucideIcons.xCircle
                          : LucideIcons.info;                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppTokens.space3),
                    child: AppCard(
                      padding: const EdgeInsets.all(AppTokens.space4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: softColor,
                              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                            ),
                            child: Icon(
                              icon,
                              size: 20,
                              color: color,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  Formatters.imei(imei),
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                const SizedBox(height: 4),
                                Text(result, style: Theme.of(context).textTheme.bodySmall),
                                if (createdAt != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    Formatters.dateTime(createdAt),
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }
}
