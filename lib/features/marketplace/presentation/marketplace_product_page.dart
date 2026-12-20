import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/negotiation_target.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../negotiations/presentation/negotiation_product_view.dart';

class MarketplaceProductPage extends ConsumerWidget {
  const MarketplaceProductPage({super.key, required this.productId});

  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final targetAsync = ref.watch(negotiationTargetProvider(productId));
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.go('/repasses'),
              icon: const Icon(LucideIcons.arrowLeft, size: 16),
              label: const Text('Voltar ao marketplace'),
            ),
          ),
          const SizedBox(height: AppTokens.space2),
          targetAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(
              child: EmptyState(
                icon: LucideIcons.alertTriangle,
                title: 'Não foi possível carregar o produto',
                message: '$error',
                actionLabel: 'Voltar',
                onAction: () => context.go('/repasses'),
              ),
            ),
            data: (target) {
              if (target == null) {
                return AppCard(
                  child: EmptyState(
                    icon: LucideIcons.packageSearch,
                    title: 'Anúncio não encontrado',
                    message:
                        'O produto pode ter sido vendido, pausado ou removido do marketplace.',
                    actionLabel: 'Explorar marketplace',
                    onAction: () => context.go('/repasses'),
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PageHeader(
                    title: 'Detalhes do produto',
                    subtitle: target.storeName,
                  ),
                  const SizedBox(height: AppTokens.space4),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: NegotiationProductView(
                      target: target,
                      actions: _Actions(target: target),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.target});

  final NegotiationTarget target;

  Future<void> _openWhatsApp(BuildContext context) async {
    final whatsapp = target.storeWhatsapp;
    if (whatsapp == null || whatsapp.trim().isEmpty) return;
    final uri = Uri.parse(
      'https://wa.me/$whatsapp?text=Tenho interesse no ${target.title}',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        AppSnackbar.error(context, 'Não foi possível abrir o WhatsApp.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (target.isMine) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.info, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Este anúncio é seu. Acompanhe as propostas recebidas na área de Propostas.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () =>
                      context.go('/produtos/editar/${target.productId}'),
                  icon: const Icon(LucideIcons.pencil, size: 16),
                  label: const Text('Editar produto'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/propostas'),
                  icon: const Icon(LucideIcons.inbox, size: 16),
                  label: const Text('Ver propostas'),
                ),
              ],
            ),
          ],
        ),
      );
    }
    final hasWhatsapp =
        target.storeWhatsapp != null && target.storeWhatsapp!.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GradientButton(
          label: 'Enviar proposta',
          icon: LucideIcons.repeat2,
          expand: true,
          onPressed: () =>
              context.go('/propostas/nova?produto=${target.productId}'),
        ),
        if (hasWhatsapp) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, AppTokens.touchButton),
            ),
            onPressed: () => _openWhatsApp(context),
            icon: const Icon(LucideIcons.messageCircle, size: 16),
            label: const Text('Falar no WhatsApp'),
          ),
        ],
      ],
    );
  }
}
