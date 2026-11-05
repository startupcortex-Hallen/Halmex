import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/product.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/product_image.dart';
import '../../../shared/widgets/status_badge.dart';

class MarketplacePage extends ConsumerStatefulWidget {
  const MarketplacePage({super.key});

  @override
  ConsumerState<MarketplacePage> createState() => _MarketplacePageState();
}

class _MarketplacePageState extends ConsumerState<MarketplacePage> {
  bool _accepted = false;
  bool _termsChecked = false;

  @override
  Widget build(BuildContext context) {
    if (!_accepted) return _buildTerms(context);
    return _buildMarketplace(context);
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
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                          ),
                          child: const Icon(LucideIcons.shieldCheck, color: AppColors.primary),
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
                      text: 'O BriquePRO só exibe os anúncios: não participa da negociação, não garante item, pagamento nem entrega.',
                    ),
                    const _TermItem(
                      text: 'O negócio é fechado direto entre você e outro revendedor, fora do app (WhatsApp).',
                    ),
                    const _TermItem(
                      text: 'Ao publicar, o WhatsApp informado fica visível para assinantes que revelarem o contato.',
                    ),
                    const _TermItem(
                      text: 'Anúncio de item de procedência duvidosa, falsificado ou enganoso é proibido e leva à suspensão.',
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.warningSoft,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        children: [
                          Icon(LucideIcons.alertTriangle, size: 18, color: AppColors.warning),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Negocie por sua conta e risco. Desconfie de preço bom demais e confira o IMEI antes de pagar.',
                              style: TextStyle(
                                fontFamily: 'Sora',
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.warning,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: () {},
                      icon: const Icon(LucideIcons.externalLink, size: 15),
                      label: const Text('Ler os termos completos do marketplace'),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _termsChecked,
                      onChanged: (value) => setState(() => _termsChecked = value ?? false),
                      title: const Text(
                        'Li e concordo com os Termos do Marketplace. Entendo que o BriquePRO não participa nem se responsabiliza pelas negociações.',
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    const SizedBox(height: 8),
                    GradientButton(
                      label: 'Concordar e usar o marketplace',
                      icon: LucideIcons.shieldCheck,
                      expand: true,
                      onPressed: _termsChecked ? () => setState(() => _accepted = true) : null,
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

  Widget _buildMarketplace(BuildContext context) {
    final products = ref.watch(productsProvider).valueOrNull ?? [];
    final available = products.where((e) => e.status == ProductStatus.available).toList();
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
                onPressed: () => _showPublishDialog(context),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          AppCard(
            child: Row(
              children: [
                const Icon(LucideIcons.info, size: 18, color: AppColors.info),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'O BriquePRO não participa da negociação. Combine tudo pelo WhatsApp e confira o IMEI antes de pagar.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          Text(
            '${available.length} anúncio${available.length == 1 ? '' : 's'} disponível(is)',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppTokens.space2),
          if (available.isEmpty)
            AppCard(
              child: EmptyState(
                icon: LucideIcons.store,
                title: 'Nenhum anúncio disponível',
                message: 'Publique um produto do seu estoque para aparecer no marketplace.',
                actionLabel: 'Publicar anúncio',
                onAction: () => _showPublishDialog(context),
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
                final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: available
                      .map(
                        (product) => SizedBox(
                          width: width,
                          child: _MarketplaceCard(product: product),
                        ),
                      )
                      .toList(),
                );
              },
            ),
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }

  Future<void> _showPublishDialog(BuildContext context) async {
    final products = ref.read(productsProvider).valueOrNull ?? [];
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
              Text('Publicar anúncio', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Escolha um produto do estoque. O anúncio será exibido com o preço sugerido.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              ...products.map(
                (product) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: ProductImage(url: product.imageUrl, size: 44),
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
    if (selected == null) return;
    if (context.mounted) {
      AppSnackbar.success(context, 'Anúncio de “${selected.name}” publicado no marketplace.');
    }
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
            decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _MarketplaceCard extends StatelessWidget {
  const _MarketplaceCard({required this.product});

  final Product product;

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
              aspectRatio: 1.55,
              child: product.imageUrl == null
                  ? Container(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      child: const Icon(LucideIcons.smartphone, size: 38),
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
                    StatusBadge(
                      label: product.condition,
                      tone: BadgeTone.neutral,
                      compact: true,
                    ),
                    const Spacer(),
                    Text(
                      '${product.stockQuantity} un',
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
                      backgroundColor: AppColors.primarySoft,
                      foregroundColor: AppColors.primary,
                    ),
                    onPressed: () async {
                      final uri = Uri.parse('https://wa.me/5511999999999?text=Tenho interesse no ${product.name}');
                      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
                        if (context.mounted) {
                          AppSnackbar.error(context, 'Não foi possível abrir o WhatsApp.');
                        }
                      }
                    },
                    icon: const Icon(LucideIcons.messageCircle, size: 15),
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
