import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/marketplace_listing.dart';
import '../../../core/models/product.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/image_url.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/negotiation_badge.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/status_badge.dart';

class MarketplacePage extends ConsumerStatefulWidget {
  const MarketplacePage({super.key});

  @override
  ConsumerState<MarketplacePage> createState() => _MarketplacePageState();
}

class _MarketplacePageState extends ConsumerState<MarketplacePage> {
  bool _termsChecked = false;

  @override
  Widget build(BuildContext context) {
    final terms = ref.watch(marketplaceTermsProvider);
    return terms.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) =>
          Center(child: Text('Erro ao carregar marketplace: $error')),
      data: (accepted) =>
          accepted ? _buildMarketplace(context) : _buildTerms(context),
    );
  }

  Widget _buildTerms(BuildContext context) {
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            title: 'Marketplace de revendedores',
            subtitle: 'Oportunidades',
          ),
          const SizedBox(height: AppTokens.space4),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: context.palette.primarySoft,
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusSm,
                            ),
                          ),
                          child: Icon(
                            LucideIcons.shieldCheck,
                            color: context.palette.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Antes de usar o marketplace',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                'Leia e aceite as regras para ver e publicar anúncios.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const _TermItem(
                      text:
                          'O HALMEX só exibe os anúncios: não participa da negociação, não garante item, pagamento nem entrega.',
                    ),
                    const _TermItem(
                      text:
                          'O negócio é fechado direto entre você e outro revendedor, fora do app (WhatsApp).',
                    ),
                    const _TermItem(
                      text:
                          'Ao publicar, o WhatsApp informado fica visível para assinantes que revelarem o contato.',
                    ),
                    const _TermItem(
                      text:
                          'Anúncio de item de procedência duvidosa, falsificado ou enganoso é proibido e leva à suspensão.',
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.palette.warningSoft,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(
                          color: context.palette.warning.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.alertTriangle,
                            size: 18,
                            color: context.palette.warning,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Negocie por sua conta e risco. Desconfie de preço bom demais e confira o IMEI antes de pagar.',
                              style: TextStyle(
                                fontFamily: 'Sora',
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: context.palette.warning,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: () => _showTermsDialog(context),
                      icon: const Icon(LucideIcons.externalLink, size: 15),
                      label: const Text(
                        'Ler os termos completos do marketplace',
                      ),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _termsChecked,
                      onChanged: (value) =>
                          setState(() => _termsChecked = value ?? false),
                      title: const Text(
                        'Li e concordo com os Termos do Marketplace. Entendo que o HALMEX não participa nem se responsabiliza pelas negociações.',
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    const SizedBox(height: 8),
                    GradientButton(
                      label: 'Concordar e usar o marketplace',
                      icon: LucideIcons.shieldCheck,
                      expand: true,
                      onPressed: _termsChecked ? _acceptTerms : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }

  Future<void> _acceptTerms() async {
    try {
      await ref.read(repositoryProvider).acceptMarketplaceTerms();
      ref.invalidate(marketplaceTermsProvider);
      ref.invalidate(marketplaceFeedProvider);
    } catch (error) {
      if (mounted)
        AppSnackbar.error(context, 'Erro ao aceitar os termos: $error');
    }
  }

  Widget _buildMarketplace(BuildContext context) {
    final feedAsync = ref.watch(marketplaceFeedProvider);
    final products = ref.watch(productsProvider).valueOrNull ?? [];
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Marketplace de revendedores',
            subtitle: 'Oportunidades entre revendedores',
            actions: [
              GradientButton(
                label: 'Publicar anúncio',
                icon: LucideIcons.plus,
                onPressed: () => _showPublishDialog(context, products),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          AppCard(
            child: Row(
              children: [
                Icon(LucideIcons.info, size: 18, color: context.palette.info),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'O HALMEX não participa da negociação. Combine tudo pelo WhatsApp e confira o IMEI antes de pagar.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          feedAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppTokens.space10),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) =>
                AppCard(child: Text('Erro ao carregar anúncios: $error')),
            data: (listings) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${listings.length} anúncio${listings.length == 1 ? '' : 's'} disponível(is)',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppTokens.space2),
                if (listings.isEmpty)
                  AppCard(
                    child: EmptyState(
                      icon: LucideIcons.store,
                      title: 'Nenhum anúncio disponível',
                      message:
                          'Publique um produto do seu estoque para aparecer no marketplace.',
                      actionLabel: 'Publicar anúncio',
                      onAction: () => _showPublishDialog(context, products),
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 1100
                          ? 4
                          : constraints.maxWidth >= 800
                          ? 3
                          : constraints.maxWidth >= 560
                          ? 2
                          : 1;
                      final width =
                          (constraints.maxWidth - (columns - 1) * 12) / columns;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: listings
                            .map(
                              (listing) => SizedBox(
                                width: width,
                                child: _MarketplaceCard(
                                  listing: listing,
                                  onUnpublish: listing.isMine
                                      ? () => _unpublish(listing)
                                      : null,
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }

  Future<void> _unpublish(MarketplaceListing listing) async {
    try {
      await ref
          .read(repositoryProvider)
          .unpublishMarketplaceListing(listing.id);
      ref.invalidate(marketplaceFeedProvider);
      if (mounted) AppSnackbar.success(context, 'Anúncio pausado.');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro ao pausar anúncio: $error');
    }
  }

  Future<void> _showPublishDialog(
    BuildContext context,
    List<Product> products,
  ) async {
    if (products.isEmpty) {
      AppSnackbar.error(context, 'Cadastre um produto antes de publicar.');
      return;
    }
    final selected = await showModalBottomSheet<Product>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Publicar anúncio',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Escolha um produto do estoque. O anúncio será exibido com o preço informado.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              ...products.map(
                (product) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    LucideIcons.package,
                    color: context.palette.primary,
                  ),
                  title: Text(product.name),
                  subtitle: Text(Formatters.currency(product.priceCents)),
                  trailing: const Icon(LucideIcons.chevronRight, size: 16),
                  onTap: () => Navigator.of(context).pop(product),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected == null || !context.mounted) return;

    final priceController = TextEditingController(
      text: Formatters.centsToInput(selected.priceCents),
    );
    final descriptionController = TextEditingController(
      text: selected.description,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(selected.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Preço no anúncio (R\$)',
                prefixText: 'R\$ ',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descriptionController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Descrição do anúncio',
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
            child: const Text('Publicar'),
          ),
        ],
      ),
    );
    final priceCents = Formatters.parseCurrencyToCents(priceController.text);
    final description = descriptionController.text.trim();
    priceController.dispose();
    descriptionController.dispose();
    if (confirmed != true || priceCents <= 0 || !context.mounted) return;

    try {
      await ref
          .read(repositoryProvider)
          .publishMarketplaceListing(
            productId: selected.id,
            priceCents: priceCents,
            description: description,
          );
      ref.invalidate(marketplaceFeedProvider);
      if (context.mounted)
        AppSnackbar.success(context, 'Anúncio publicado no marketplace.');
    } catch (error) {
      if (context.mounted)
        AppSnackbar.error(context, 'Não foi possível publicar: $error');
    }
  }

  Future<void> _showTermsDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Termos do Marketplace'),
        content: const SingleChildScrollView(
          child: Text(
            'O HALMEX apenas exibe anúncios de revendedores. Não participa da negociação, '
            'não garante o item, o pagamento nem a entrega. O contato e a negociação acontecem '
            'diretamente entre as partes, fora do aplicativo. É proibido anunciar item de '
            'procedência duvidosa, falsificado ou enganoso. Confira o IMEI e negocie por sua conta e risco.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }
}

class _TermItem extends StatelessWidget {
  const _TermItem({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 6),
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: context.palette.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _MarketplaceCard extends StatelessWidget {
  const _MarketplaceCard({required this.listing, this.onUnpublish});

  final MarketplaceListing listing;
  final VoidCallback? onUnpublish;

  @override
  Widget build(BuildContext context) {
    final hasImage = listing.imageUrl?.trim().isNotEmpty ?? false;
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: listing.productId.isEmpty
          ? null
          : () => context.go('/repasses/${listing.productId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppTokens.radiusMd),
            ),
            child: AspectRatio(
              aspectRatio: 1.55,
              child: !hasImage
                  ? Container(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      child: const Icon(LucideIcons.smartphone, size: 38),
                    )
                  : Image.network(
                      resolveImageUrl(listing.imageUrl),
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
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        listing.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    if (listing.isMine)
                      const StatusBadge(
                        label: 'Seu anúncio',
                        tone: BadgeTone.info,
                        compact: true,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  Formatters.currency(listing.priceCents),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontFamily: 'Outfit',
                    color: context.palette.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  listing.storeName,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (listing.city != null || listing.state != null)
                  Text(
                    [listing.city, listing.state]
                        .whereType<String>()
                        .where((e) => e.isNotEmpty)
                        .join(' · '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if ((listing.description).trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    listing.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    StatusBadge(
                      label: listing.condition,
                      tone: BadgeTone.neutral,
                      compact: true,
                    ),
                    const SizedBox(width: 6),
                    NegotiationModeBadge(
                      mode: listing.negotiation.mode,
                      compact: true,
                    ),
                    const Spacer(),
                    if (onUnpublish != null)
                      IconButton(
                        tooltip: 'Pausar anúncio',
                        onPressed: onUnpublish,
                        icon: const Icon(LucideIcons.pauseCircle, size: 18),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  height: 38,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: context.palette.primarySoft,
                      foregroundColor: context.palette.primary,
                    ),
                    onPressed: listing.productId.isEmpty
                        ? null
                        : () => context.go('/repasses/${listing.productId}'),
                    icon: const Icon(LucideIcons.repeat2, size: 15),
                    label: const Text('Ver detalhes e propor'),
                  ),
                ),
                if (listing.whatsapp != null &&
                    listing.whatsapp!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    height: 36,
                    child: TextButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse(
                          'https://wa.me/${listing.whatsapp}?text=Tenho interesse no ${listing.title}',
                        );
                        if (!await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        )) {
                          if (context.mounted) {
                            AppSnackbar.error(
                              context,
                              'Não foi possível abrir o WhatsApp.',
                            );
                          }
                        }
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
