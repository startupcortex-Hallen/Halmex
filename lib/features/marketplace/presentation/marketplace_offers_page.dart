import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/models/vip_supplier.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/status_badge.dart';

class MarketplaceOffersPage extends ConsumerWidget {
  const MarketplaceOffersPage({super.key});

  static const _coursePriceCents = 3700;
  static const _suppliersFallbackPriceCents = 10700;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final directoryAsync = ref.watch(vipSupplierDirectoryProvider);
    return directoryAsync.when(
      loading: () => _buildPage(context, ref, null),
      error: (_, __) => _buildPage(context, ref, null),
      data: (directory) => _buildPage(context, ref, directory),
    );
  }

  Widget _buildPage(
    BuildContext context,
    WidgetRef ref,
    VipSupplierDirectory? directory,
  ) {
    final palette = context.palette;
    final suppliersPrice =
        directory?.settings.priceCents ?? _suppliersFallbackPriceCents;
    final hasSuppliersAccess = directory?.hasAccess ?? false;
    final suppliersPending = directory?.isPurchasePending ?? false;

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            title: 'Marketplace',
            subtitle: 'Cursos, comunidade e fornecedores selecionados',
          ),
          const SizedBox(height: AppTokens.space4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppTokens.space5),
            decoration: BoxDecoration(
              gradient: palette.primaryGradient,
              borderRadius: BorderRadius.circular(AppTokens.radiusLg),
              boxShadow: [
                BoxShadow(
                  color: palette.primary.withValues(alpha: 0.25),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: palette.onPrimary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    border: Border.all(
                      color: palette.onPrimary.withValues(alpha: 0.24),
                    ),
                  ),
                  child: Icon(
                    LucideIcons.store,
                    color: palette.onPrimary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Turbine seu negócio com produtos HALMEX',
                        style: TextStyle(
                          fontFamily: 'Sora',
                          fontSize: Responsive.isMobile(context) ? 17 : 21,
                          fontWeight: FontWeight.w800,
                          color: palette.onPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Curso com comunidade e Lista VIP de Fornecedores vendidos à parte, '
                        'com pagamento único e acesso imediato.',
                        style: TextStyle(
                          fontFamily: 'Sora',
                          fontSize: 12,
                          height: 1.45,
                          color: palette.onPrimary.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space5),
          ResponsiveGrid(
            mobile: 1,
            tablet: 2,
            desktop: 2,
            children: [
              _OfferCard(
                icon: LucideIcons.graduationCap,
                badgeLabel: 'CURSO + COMUNIDADE',
                badgeTone: BadgeTone.info,
                title: 'Curso + Comunidade',
                description:
                    'Curso completo em vídeo mais acesso à comunidade de revendedores '
                    'para aprender, trocar estratégias e aumentar suas vendas.',
                priceCents: _coursePriceCents,
                priceNote: 'pagamento único · acesso pela Kiwify',
                bullets: const [
                  'Curso completo em vídeo',
                  'Comunidade exclusiva de revendedores',
                  'Acesso liberado pela Kiwify',
                ],
                action: GradientButton(
                  label:
                      'Quero entrar por ${Formatters.currency(_coursePriceCents)}',
                  icon: LucideIcons.externalLink,
                  expand: true,
                  onPressed: () => _openCourseCommunity(context),
                ),
              ),
              _OfferCard(
                icon: LucideIcons.users,
                badgeLabel: hasSuppliersAccess
                    ? 'ACESSO LIBERADO'
                    : suppliersPending
                    ? 'PAGAMENTO EM ANDAMENTO'
                    : 'LISTA DE FORNECEDORES',
                badgeTone: hasSuppliersAccess
                    ? BadgeTone.success
                    : suppliersPending
                    ? BadgeTone.warning
                    : BadgeTone.warning,
                title: 'Lista VIP de Fornecedores',
                description:
                    'Contatos selecionados de fornecedores de iPhones e acessórios, '
                    'com acesso ao grupo VIP de ofertas e oportunidades.',
                priceCents: suppliersPrice,
                priceNote: 'pagamento único · acesso dentro do HALMEX',
                bullets: const [
                  'Contatos organizados por estado',
                  'Grupo VIP de ofertas',
                  'Pagamento único via Pix ou cartão',
                ],
                action: GradientButton(
                  label: hasSuppliersAccess
                      ? 'Acessar lista de fornecedores'
                      : suppliersPending
                      ? 'Acompanhar pagamento'
                      : 'Quero a lista por ${Formatters.currency(suppliersPrice)}',
                  icon: hasSuppliersAccess
                      ? LucideIcons.users
                      : LucideIcons.externalLink,
                  expand: true,
                  onPressed: hasSuppliersAccess || suppliersPending
                      ? () => context.go('/fornecedores')
                      : () => _openExternalProduct(
                          context,
                          AppConfig.suppliersProductUrl,
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          AppCard(
            padding: const EdgeInsets.all(AppTokens.space4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  LucideIcons.shieldCheck,
                  size: 18,
                  color: context.palette.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Produtos vendidos à parte do plano HALMEX. Curso + Comunidade e '
                    'Lista de Fornecedores são processados pela Kiwify.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openCourseCommunity(BuildContext context) async {
    final url = AppConfig.courseCommunityUrl.trim();
    if (url.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Inscrição em breve'),
          content: const Text(
            'O link de inscrição do Curso + Comunidade está sendo configurado. '
            'Fale com o suporte para garantir sua vaga.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Fechar'),
            ),
          ],
        ),
      );
      return;
    }
    await _openExternalProduct(context, url);
  }

  Future<void> _openExternalProduct(BuildContext context, String url) async {
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      AppSnackbar.error(context, 'Link de inscrição inválido.');
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      AppSnackbar.error(context, 'Não foi possível abrir o link.');
    }
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.icon,
    required this.badgeLabel,
    required this.badgeTone,
    required this.title,
    required this.description,
    required this.priceCents,
    required this.priceNote,
    required this.bullets,
    required this.action,
  });

  final IconData icon;
  final String badgeLabel;
  final BadgeTone badgeTone;
  final String title;
  final String description;
  final int priceCents;
  final String priceNote;
  final List<String> bullets;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: palette.primarySoft,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(
                    color: palette.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Icon(icon, color: palette.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatusBadge(label: badgeLabel, tone: badgeTone),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            description,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 14),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              Text(
                Formatters.currency(priceCents),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontFamily: 'Outfit',
                  color: palette.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(priceNote, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          ...bullets.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.check, size: 14, color: palette.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(item, style: theme.textTheme.bodySmall)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          action,
        ],
      ),
    );
  }
}
