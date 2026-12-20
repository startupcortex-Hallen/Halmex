import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/product.dart';
import '../../../core/models/store.dart';
import '../../../core/models/store_photo.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/image_url.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/negotiation_badge.dart';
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
              message:
                  'O link pode ter expirado ou a loja ainda não está pública.',
              actionLabel: 'Voltar',
              onAction: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
        data: (store) {
          final photos =
              ref.watch(storePhotosProvider(store.id)).valueOrNull ??
              const <StorePhoto>[];
          return productsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) =>
                Center(child: Text('Erro ao carregar produtos: $error')),
            data: (products) =>
                _Storefront(store: store, products: products, photos: photos),
          );
        },
      ),
    );
  }
}

class _Storefront extends StatelessWidget {
  const _Storefront({
    required this.store,
    required this.products,
    required this.photos,
  });

  final Store store;
  final List<Product> products;
  final List<StorePhoto> photos;

  @override
  Widget build(BuildContext context) {
    final isMobile =
        MediaQuery.sizeOf(context).width < AppTokens.mobileBreakpoint;
    final palette = context.palette;
    final visibleProducts = store.syncProducts
        ? products.where((product) => product.stockQuantity > 0).toList()
        : products;
    final accent = _hexColor(store.primaryColor, palette.primary);
    final accentForeground =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.light
        ? Colors.black
        : Colors.white;
    final address = [
      store.street,
      store.addressNumber,
      store.neighborhood,
      store.city,
      store.state,
    ].where((item) => item != null && item.trim().isNotEmpty).join(', ');
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: isMobile ? 220 : 300,
          pinned: true,
          backgroundColor: palette.surfaceSubtle,
          foregroundColor: Colors.white,
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(
              fit: StackFit.expand,
              children: [
                (store.coverUrl?.trim().isEmpty ?? true)
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              context.palette.surfaceElevated,
                              context.palette.background,
                            ],
                          ),
                        ),
                      )
                    : Image.network(
                        resolveImageUrl(store.coverUrl),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            ColoredBox(color: palette.surfaceSubtle),
                      ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0, 0.35, 1],
                      colors: [
                        Colors.black54,
                        Colors.transparent,
                        Colors.black87,
                      ],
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
                  horizontal: isMobile
                      ? AppTokens.pagePaddingMobile
                      : AppTokens.pagePaddingDesktop,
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
                          backgroundColor: palette.surface,
                          child: (store.logoUrl?.trim().isEmpty ?? true)
                              ? const AppLogo(compact: true, height: 40)
                              : ClipOval(
                                  child: Image.network(
                                    resolveImageUrl(store.logoUrl),
                                    width: isMobile ? 64 : 84,
                                    height: isMobile ? 64 : 84,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const AppLogo(
                                      compact: true,
                                      height: 40,
                                    ),
                                  ),
                                ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                store.storeTitle.isEmpty
                                    ? store.name
                                    : store.storeTitle,
                                style: Theme.of(context).textTheme.displaySmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                store.bio.isEmpty
                                    ? (store.description.isEmpty
                                          ? 'Produtos com procedência e atendimento direto.'
                                          : store.description)
                                    : store.bio,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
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
                        if (address.isNotEmpty)
                          StatusBadge(
                            label: address,
                            tone: BadgeTone.neutral,
                            icon: LucideIcons.mapPin,
                          ),
                        StatusBadge(
                          label: '${visibleProducts.length} produto(s)',
                          tone: BadgeTone.success,
                          icon: LucideIcons.package,
                        ),
                      ],
                    ),
                    if (photos.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 92,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: photos.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, index) => ClipRRect(
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusSm,
                            ),
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: Image.network(
                                resolveImageUrl(photos[index].url),
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => ColoredBox(
                                  color: context.palette.surface,
                                  child: Icon(
                                    LucideIcons.imageOff,
                                    color: context.palette.textMuted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (store.whatsapp != null &&
                        store.whatsapp!.trim().isNotEmpty)
                      SizedBox(
                        width: isMobile ? double.infinity : 260,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: accentForeground,
                            minimumSize: const Size(0, AppTokens.touchButton),
                          ),
                          onPressed: () async {
                            final uri = Uri.parse(
                              'https://wa.me/${store.whatsapp}?text=Olá! Vi sua loja no HALMEX.',
                            );
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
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
                    if (visibleProducts.isEmpty)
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
                          final width =
                              (constraints.maxWidth - (columns - 1) * 12) /
                              columns;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: visibleProducts
                                .map(
                                  (product) => SizedBox(
                                    width: width,
                                    child: _PublicProductCard(
                                      product: product,
                                      store: store,
                                      accent: accent,
                                    ),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
                    const SizedBox(height: 40),
                    Center(
                      child: Text(
                        'Vitrine criada com HALMEX',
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

class _PublicProductCard extends StatefulWidget {
  const _PublicProductCard({
    required this.product,
    required this.store,
    required this.accent,
  });

  final Product product;
  final Store store;
  final Color accent;

  @override
  State<_PublicProductCard> createState() => _PublicProductCardState();
}

class _PublicProductCardState extends State<_PublicProductCard> {
  int _selectedImage = 0;

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final store = widget.store;
    final accent = widget.accent;
    final images = <String>{
      ...product.imageUrls.where((url) => url.trim().isNotEmpty),
      if (product.imageUrl != null && product.imageUrl!.trim().isNotEmpty)
        product.imageUrl!,
    }.toList();
    final selectedImage = images.isEmpty
        ? null
        : images[_selectedImage.clamp(0, images.length - 1)];

    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => context.go('/loja/${store.slug}/produto/${product.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppTokens.radiusMd),
            ),
            child: AspectRatio(
              aspectRatio: 1.5,
              child: selectedImage == null
                  ? Container(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      child: const Icon(LucideIcons.smartphone, size: 40),
                    )
                  : Image.network(
                      resolveImageUrl(selectedImage),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                        child: const Icon(LucideIcons.imageOff),
                      ),
                    ),
            ),
          ),
          if (images.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: SizedBox(
                height: 52,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: images.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final selected = index == _selectedImage;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedImage = index),
                      child: Container(
                        width: 52,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: selected
                                ? accent
                                : Theme.of(context).colorScheme.outlineVariant,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.network(
                            resolveImageUrl(images[index]),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const Icon(LucideIcons.imageOff, size: 18),
                          ),
                        ),
                      ),
                    );
                  },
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
                    color: accent,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          StatusBadge(
                            label: product.condition,
                            tone: BadgeTone.neutral,
                            compact: true,
                          ),
                          NegotiationModeBadge(
                            mode: product.negotiation.mode,
                            compact: true,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      product.stockQuantity > 0 ? 'Disponível' : 'Esgotado',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 38,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor:
                          ThemeData.estimateBrightnessForColor(accent) ==
                              Brightness.light
                          ? Colors.black
                          : Colors.white,
                    ),
                    onPressed: () =>
                        context.go('/loja/${store.slug}/produto/${product.id}'),
                    icon: const Icon(LucideIcons.repeat2, size: 14),
                    label: const Text('Ver detalhes e propor'),
                  ),
                ),
                if (store.whatsapp != null &&
                    store.whatsapp!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    height: 38,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse(
                          'https://wa.me/${store.whatsapp}?text=Tenho interesse no ${product.name}',
                        );
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      },
                      icon: const Icon(LucideIcons.messageCircle, size: 14),
                      label: const Text('Tenho interesse'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Color _hexColor(String? value, Color fallback) {
  final hex = (value ?? '').replaceAll('#', '').trim();
  if (hex.length == 6) {
    final parsed = int.tryParse(hex, radix: 16);
    if (parsed != null) return Color(0xFF000000 | parsed);
  }
  return fallback;
}
