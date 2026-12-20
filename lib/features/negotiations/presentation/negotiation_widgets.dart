import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/product_negotiation.dart';
import '../../../core/models/product_proposal.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/negotiation_badge.dart';
import '../../../shared/widgets/status_badge.dart';

class ProposalStatusBadge extends StatelessWidget {
  const ProposalStatusBadge({
    super.key,
    required this.status,
    this.compact = true,
  });

  final ProposalStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (tone, icon) = switch (status) {
      ProposalStatus.pending => (BadgeTone.warning, LucideIcons.clock),
      ProposalStatus.accepted => (BadgeTone.success, LucideIcons.checkCircle2),
      ProposalStatus.rejected => (BadgeTone.danger, LucideIcons.xCircle),
      ProposalStatus.canceled => (BadgeTone.neutral, LucideIcons.ban),
      ProposalStatus.countered => (BadgeTone.info, LucideIcons.repeat2),
    };
    return StatusBadge(
      label: status.label,
      tone: tone,
      icon: icon,
      compact: compact,
    );
  }
}

/// Resumo curto da oferta (produto e/ou dinheiro) para listas e cartões.
String proposalOfferSummary(ProductProposal proposal) {
  final parts = <String>[];
  if (proposal.hasOfferedProduct) {
    parts.add(proposal.offeredProductName.trim());
  }
  if (proposal.offerType.includesCash) {
    parts.add(Formatters.currency(proposal.cashCents));
  }
  return parts.isEmpty ? proposal.offerType.label : parts.join(' + ');
}

String proposalRoundLabel(ProductProposal proposal) {
  if (proposal.offerRound <= 1) return 'Proposta inicial';
  return 'Contraproposta #${proposal.offerRound}';
}

class NegotiationPreferencesCard extends StatelessWidget {
  const NegotiationPreferencesCard({
    super.key,
    required this.negotiation,
    this.targetCategory,
  });

  final ProductNegotiation negotiation;
  final String? targetCategory;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final categoryParts = <String>[
      if (negotiation.acceptSameCategory) 'Categorias semelhantes',
      if (negotiation.acceptOtherCategories) 'Outras categorias',
      ...negotiation.acceptedCategories,
    ];
    final categoryText = categoryParts.isEmpty
        ? 'Nenhuma categoria aceita'
        : categoryParts.toSet().join(' · ');
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: palette.primarySoft,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                ),
                child: Icon(
                  LucideIcons.repeat2,
                  size: 18,
                  color: palette.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Condições de negociação',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      negotiation.mode.label,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              NegotiationModeBadge(mode: negotiation.mode, hideCashOnly: false),
            ],
          ),
          const SizedBox(height: 14),
          _InfoRow(
            icon: LucideIcons.banknote,
            label: 'Mínimo em dinheiro',
            value: negotiation.minCashCents > 0
                ? Formatters.currency(negotiation.minCashCents)
                : 'Sem valor mínimo',
          ),
          if (negotiation.mode.acceptsProduct) ...[
            const SizedBox(height: 10),
            _InfoRow(
              icon: LucideIcons.tag,
              label: 'Categorias aceitas',
              value: targetCategory != null && targetCategory!.trim().isNotEmpty
                  ? '$categoryText (anúncio: $targetCategory)'
                  : categoryText,
            ),
            const SizedBox(height: 10),
            _InfoRow(
              icon: LucideIcons.messageCircle,
              label: 'Propostas personalizadas',
              value:
                  negotiation.mode == NegotiationMode.openToOffers ||
                      negotiation.acceptCustomProposals
                  ? 'Permitidas'
                  : 'Não permitidas',
            ),
          ],
          if (negotiation.notes.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            _InfoRow(
              icon: LucideIcons.fileText,
              label: 'Observações do vendedor',
              value: negotiation.notes.trim(),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 15,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 2),
              Text(
                value,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class OfferValuesSummary extends StatelessWidget {
  const OfferValuesSummary({
    super.key,
    required this.targetPriceCents,
    this.offeredProductCents = 0,
    this.cashCents = 0,
    this.showProduct = false,
    this.showCash = false,
  });

  final int targetPriceCents;
  final int offeredProductCents;
  final int cashCents;
  final bool showProduct;
  final bool showCash;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final total =
        (showProduct ? offeredProductCents : 0) + (showCash ? cashCents : 0);
    final difference = targetPriceCents - total;
    final (differenceLabel, differenceColor) = difference > 0
        ? (
            'Faltam ${Formatters.currency(difference)} para o valor anunciado',
            palette.warning,
          )
        : difference < 0
        ? (
            'Oferta ${Formatters.currency(-difference)} acima do valor anunciado',
            palette.success,
          )
        : ('Oferta igual ao valor anunciado', palette.primary);
    return Column(
      children: [
        _ValueRow(
          label: 'Valor anunciado',
          value: Formatters.currency(targetPriceCents),
        ),
        if (showProduct) ...[
          const SizedBox(height: 8),
          _ValueRow(
            label: 'Produto oferecido (estimado)',
            value: Formatters.currency(offeredProductCents),
          ),
        ],
        if (showCash) ...[
          const SizedBox(height: 8),
          _ValueRow(
            label: 'Dinheiro oferecido',
            value: Formatters.currency(cashCents),
          ),
        ],
        const SizedBox(height: 10),
        const Divider(height: 1),
        const SizedBox(height: 10),
        _ValueRow(
          label: 'Total da proposta',
          value: Formatters.currency(total),
          bold: true,
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: differenceColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            border: Border.all(color: differenceColor.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.scale, size: 16, color: differenceColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  differenceLabel,
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: differenceColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: bold ? 16 : 14,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            color: bold
                ? context.palette.primary
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}
