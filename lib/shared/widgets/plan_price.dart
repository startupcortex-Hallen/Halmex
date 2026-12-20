import 'package:flutter/material.dart';

import '../../core/models/plan.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/formatters.dart';
import 'status_badge.dart';

class PlanPrice extends StatelessWidget {
  const PlanPrice({super.key, required this.plan, this.compact = false});

  final Plan plan;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final period = plan.cycleMonths == 1
        ? 'por mês'
        : 'a cada ${plan.cycleMonths} meses';
    final priceStyle =
        (compact ? theme.textTheme.titleMedium : theme.textTheme.displaySmall)
            ?.copyWith(
              fontFamily: 'Outfit',
              color: palette.primary,
              fontWeight: FontWeight.w700,
              height: 1.05,
            );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (plan.hasDiscount) ...[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                Formatters.currency(plan.compareAtPriceCents!),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.textMuted,
                  decoration: TextDecoration.lineThrough,
                  decorationColor: palette.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              StatusBadge(
                label: '-${plan.discountPercent}%',
                tone: BadgeTone.success,
                compact: true,
              ),
              if (!compact)
                Text(
                  'Economize ${Formatters.currency(plan.savingsCents)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          SizedBox(height: compact ? 2 : 6),
        ],
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Text(Formatters.currency(plan.priceCents), style: priceStyle),
            Padding(
              padding: EdgeInsets.only(bottom: compact ? 1 : 4),
              child: Text(period, style: theme.textTheme.bodySmall),
            ),
          ],
        ),
      ],
    );
  }
}
