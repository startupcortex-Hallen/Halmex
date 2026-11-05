import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/product.dart';
import '../../../core/models/store.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/status_badge.dart';

class PublicStorePage extends ConsumerWidget {
  const PublicStorePage({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeAsync = ref.watch(publicStoreProvider(slug));
    final productsAsync = ref.watch(publicProductsProvider(slug));
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: storeAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: AppCard(
            child: EmptyState(
              icon: LucideIcons.store,
              title: 'Loja não encontrada',
              message: 'O link pode ter expirado ou a loja ainda não está pública.',
              actionLabel: 'Voltar',
              onAction: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
        data: (store) => productsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(child: Text('Erro ao carregar produtos: $error')),
          data: (products) => _Storefront(store: store, products: products),
        ),
      ),
    );
  }
}

class _Storefront extends StatelessWidget {
  const _Storefront({required this.store, required this.products});

  final Store store;
  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < AppTokens.mobileBreakpoint;
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: isMobile ? 220 : 300,
          pinned: true,
          backgroundColor: AppColors.darkBg,
          foregroundColor: Colors.white,
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(
              fit: StackFit.expand,
              children: [
                store.coverUrl == null
                    ? const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF1F1F1F), Color(0xFF111111)],
                          ),
                        ),
                      )
                    : Image.network(
                        store.coverUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(color: AppColors.darkBg),
                      ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black87],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? AppTokens.pagePaddingMobile : AppTokens.pagePaddingDesktop,
                  vertical: AppTokens.space5,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        CircleAvatar(
                          radius: isMobile ? 32 : 42,
                          backgroundColor: Colors.white,
                          child: store.logoUrl == null
                              ? const AppLogo(compact: true, height: 40)
                              : ClipOval(
                                  child: Image.network(
                                    store.logoUrl!,
                                    width: isMobile ? 64 : 84,
                                    height: isMobile ? 64 : 84,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                store.name,
                                style: Theme.of(context).textTheme.displaySmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                store.description.isEmpty
                                    ? 'Produtos com procedência e atendimento direto.'
                                    : store.description,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (store.city != null)
                          StatusBadge(
                            label: '${store.city}${store.state == null ? '' : ' · ${store.state}'}',
                            tone: BadgeTone.neutral,
                            icon: LucideIcons.mapPin,
                          ),
                        StatusBadge(
                          label: '${products.length} produto(s)',
                          tone: BadgeTone.success,
                          icon: LucideIcons.package,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (store.whatsapp != null)
                      SizedBox(
                        width: isMobile ? double.infinity : 260,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, AppTokens.touchButton),
                          ),
                          onPressed: () async {
                            final uri = Uri.parse(
                              'https://wa.me/${store.whatsapp}?text=Olá! Vi sua loja no BriquePRO.',
                            );
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          },
                          icon: const Icon(LucideIcons.messageCircle, size: 18),
                          label: const Text('Falar no WhatsApp'),
                        ),
                      ),
                    const SizedBox(height: 28),
                    Text(
                      'Produtos disponíveis',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    if (products.isEmpty)
                      AppCard(
                        child: EmptyState(
                          icon: LucideIcons.package,
                          title: 'Nenhum produto disponível',
                          message: 'A loja ainda não publicou produtos.',
                          compact: true,
                        ),
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 1000
                              ? 4
                              : constraints.maxWidth >= 720
                                  ? 3
                                  : constraints.maxWidth >= 480
                                      ? 2
                                      : 1;
                          final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: products
                                .map(
                                  (product) => SizedBox(
                                    width: width,
                                    child: _PublicProductCard(product: product, store: store),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
                    const SizedBox(height: 40),
                    Center(
                      child: Text(
                        'Vitrine criada com BriquePRO',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PublicProductCard extends StatelessWidget {
  const _PublicProductCard({required this.product, required this.store});

  final Product product;
  final Store store;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppTokens.radiusMd)),
            child: AspectRatio(
              aspectRatio: 1.5,
              child: product.imageUrl == null
                  ? Container(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      child: const Icon(LucideIcons.smartphone, size: 40),
                    )
                  : Image.network(
                      product.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        child: const Icon(LucideIcons.imageOff),
                      ),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  Formatters.currency(product.priceCents),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontFamily: 'Outfit',
                        color: AppColors.primary,
                      ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    StatusBadge(label: product.condition, tone: BadgeTone.neutral, compact: true),
                    const Spacer(),
                    Text(
                      product.stockQuantity > 0 ? 'Disponível' : 'Esgotado',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (store.whatsapp != null)
                  SizedBox(
                    width: double.infinity,
                    height: 38,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse(
                          'https://wa.me/${store.whatsapp}?text=Tenho interesse no ${product.name}',
                        );
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      },
                      icon: const Icon(LucideIcons.messageCircle, size: 14),
                      label: const Text('Tenho interesse'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
