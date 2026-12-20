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
import '../../../shared/widgets/page_scaffold.dart';
import '../../negotiations/presentation/negotiation_product_view.dart';

class PublicProductPage extends ConsumerWidget {
  const PublicProductPage({
    super.key,
    required this.slug,
    required this.productId,
  });

  final String slug;
  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeAsync = ref.watch(publicStoreProvider(slug));
    final productsAsync = ref.watch(publicProductsProvider(slug));
    final isAuthenticated = ref.watch(authStateProvider).isAuthenticated;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: PageScaffold(
          child: storeAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => AppCard(
              child: EmptyState(
                icon: LucideIcons.store,
                title: 'Loja não encontrada',
                message: 'O link pode ter expirado ou a loja não está pública.',
                actionLabel: 'Voltar',
                onAction: () => context.go('/'),
              ),
            ),
            data: (store) => productsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppTokens.space10),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) =>
                  AppCard(child: Text('Erro ao carregar produto: $error')),
              data: (products) {
                final product = products
                    .where((item) => item.id == productId)
                    .firstOrNull;
                if (product == null) {
                  return AppCard(
                    child: EmptyState(
                      icon: LucideIcons.packageSearch,
                      title: 'Produto não encontrado',
                      message:
                          'Este produto pode ter sido vendido ou removido da vitrine.',
                      actionLabel: 'Voltar para a loja',
                      onAction: () => context.go('/loja/$slug'),
                    ),
                  );
                }
                final images = <String>{
                  ...product.imageUrls.where((url) => url.trim().isNotEmpty),
                  if (product.imageUrl?.trim().isNotEmpty ?? false)
                    product.imageUrl!.trim(),
                }.toList();
                final target = NegotiationTarget(
                  productId: product.id,
                  storeId: store.id,
                  storeName: store.name,
                  storeSlug: store.slug,
                  storeWhatsapp: store.whatsapp,
                  city: store.city,
                  state: store.state,
                  title: product.name,
                  description: product.description,
                  category: product.category,
                  priceCents: product.priceCents,
                  condition: product.condition,
                  imageUrls: images,
                  brand: product.brand,
                  model: product.model,
                  storage: product.storage,
                  ram: product.ram,
                  batteryHealth: product.batteryHealth,
                  dualSim: product.dualSim,
                  negotiation: product.negotiation,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => context.go('/loja/$slug'),
                        icon: const Icon(LucideIcons.arrowLeft, size: 16),
                        label: Text('Voltar para ${store.name}'),
                      ),
                    ),
                    const SizedBox(height: AppTokens.space2),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: NegotiationProductView(
                        target: target,
                        actions: _actions(context, target, isAuthenticated),
                      ),
                    ),
                    const SizedBox(height: AppTokens.space6),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _actions(
    BuildContext context,
    NegotiationTarget target,
    bool isAuthenticated,
  ) {
    final hasWhatsapp =
        target.storeWhatsapp != null && target.storeWhatsapp!.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GradientButton(
          label: isAuthenticated
              ? 'Fazer proposta'
              : 'Entrar para fazer proposta',
          icon: LucideIcons.repeat2,
          expand: true,
          onPressed: () {
            if (isAuthenticated) {
              context.go('/propostas/nova?produto=${target.productId}');
            } else {
              final next = '/propostas/nova?produto=${target.productId}';
              context.go('/sign-in?from=${Uri.encodeQueryComponent(next)}');
            }
          },
        ),
        if (hasWhatsapp) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, AppTokens.touchButton),
            ),
            onPressed: () async {
              final uri = Uri.parse(
                'https://wa.me/${target.storeWhatsapp}?text=Tenho interesse no ${target.title}',
              );
              if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
                if (context.mounted) {
                  AppSnackbar.error(
                    context,
                    'Não foi possível abrir o WhatsApp.',
                  );
                }
              }
            },
            icon: const Icon(LucideIcons.messageCircle, size: 16),
            label: const Text('Falar no WhatsApp'),
          ),
        ],
      ],
    );
  }
}
