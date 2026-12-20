import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/models/product_negotiation.dart';
import 'status_badge.dart';

class NegotiationModeBadge extends StatelessWidget {
  const NegotiationModeBadge({
    super.key,
    required this.mode,
    this.compact = true,
    this.hideCashOnly = true,
  });

  final NegotiationMode mode;
  final bool compact;
  final bool hideCashOnly;

  @override
  Widget build(BuildContext context) {
    if (hideCashOnly && mode == NegotiationMode.cashOnly) {
      return const SizedBox.shrink();
    }
    final (icon, tone) = switch (mode) {
      NegotiationMode.cashOnly => (LucideIcons.banknote, BadgeTone.neutral),
      NegotiationMode.tradeOnly => (LucideIcons.repeat2, BadgeTone.info),
      NegotiationMode.tradePlusCash => (LucideIcons.repeat2, BadgeTone.success),
      NegotiationMode.openToOffers => (
        LucideIcons.messageCircle,
        BadgeTone.warning,
      ),
    };
    return StatusBadge(
      label: mode.shortLabel,
      tone: tone,
      icon: icon,
      compact: compact,
    );
  }
}
