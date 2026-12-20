import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/plan.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/status_badge.dart';

String formatTrialRemaining(Duration remaining) {
  if (remaining <= Duration.zero) return 'Teste encerrado';
  final days = remaining.inDays;
  final hours = remaining.inHours.remainder(24);
  final minutes = remaining.inMinutes.remainder(60);
  if (days > 0) {
    return '$days ${days == 1 ? 'dia' : 'dias'} e $hours h';
  }
  if (hours > 0) {
    return '$hours h e $minutes min';
  }
  return '$minutes min';
}

Future<void> showTrialStatusDialog({
  required BuildContext context,
  required Subscription subscription,
  VoidCallback? onSeePlans,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _TrialStatusDialog(
      subscription: subscription,
      onSeePlans: () {
        Navigator.of(dialogContext).pop();
        onSeePlans?.call();
      },
    ),
  );
}

class _TrialStatusDialog extends StatefulWidget {
  const _TrialStatusDialog({required this.subscription, this.onSeePlans});

  final Subscription subscription;
  final VoidCallback? onSeePlans;

  @override
  State<_TrialStatusDialog> createState() => _TrialStatusDialogState();
}

class _TrialStatusDialogState extends State<_TrialStatusDialog> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final subscription = widget.subscription;
    final endLocal = subscription.trialEnd?.toLocal();
    final remaining = subscription.trialRemaining;
    final endingSoon = remaining <= const Duration(hours: 24);
    final progress = subscription.trialProgress;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: palette.cardGradient,
            borderRadius: BorderRadius.circular(AppTokens.radiusXl),
            border: Border.all(color: palette.border),
            boxShadow: [
              BoxShadow(
                color: palette.shadow.withValues(
                  alpha: palette.isDark ? 0.45 : 0.14,
                ),
                blurRadius: 40,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(AppTokens.space6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: palette.primaryGradient,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: palette.primary.withValues(alpha: 0.3),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(
                          LucideIcons.gift,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Fechar',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          LucideIcons.x,
                          size: 20,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: StatusBadge(
                      label: endingSoon
                          ? 'ÚLTIMAS HORAS'
                          : 'TESTE GRÁTIS ATIVO',
                      tone: endingSoon ? BadgeTone.warning : BadgeTone.info,
                      icon: endingSoon
                          ? LucideIcons.clock
                          : LucideIcons.sparkles,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    endingSoon
                        ? 'Seu teste grátis está acabando'
                        : 'Aproveite seus 3 dias grátis',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    endLocal == null
                        ? 'Seu teste grátis está ativo. Aproveite todos os recursos do HALMEX.'
                        : 'Seu acesso gratuito termina em ${Formatters.dateTime(endLocal)}. '
                              'Você tem ${formatTrialRemaining(remaining)} para explorar o app.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _TrialCountdown(remaining: remaining),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 7,
                      backgroundColor: palette.border.withValues(alpha: 0.5),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        endingSoon ? palette.warning : palette.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${(progress * 100).round()}% do teste utilizado',
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(AppTokens.space3),
                    decoration: BoxDecoration(
                      color: palette.primarySoft,
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      border: Border.all(
                        color: palette.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          LucideIcons.shieldCheck,
                          size: 18,
                          color: palette.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Sem cartão e sem cobrança automática. Quando o teste terminar, você escolhe o plano para continuar.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: palette.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  GradientButton(
                    label: 'Ver planos',
                    icon: LucideIcons.creditCard,
                    expand: true,
                    onPressed: widget.onSeePlans,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Continuar testando'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrialCountdown extends StatelessWidget {
  const _TrialCountdown({required this.remaining});

  final Duration remaining;

  @override
  Widget build(BuildContext context) {
    final days = remaining.inDays;
    final hours = remaining.inHours.remainder(24);
    final minutes = remaining.inMinutes.remainder(60);
    return Row(
      children: [
        Expanded(
          child: _CountdownCell(
            value: '$days',
            label: days == 1 ? 'dia' : 'dias',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _CountdownCell(value: '$hours', label: 'horas'),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _CountdownCell(value: '$minutes', label: 'min'),
        ),
      ],
    );
  }
}

class _CountdownCell extends StatelessWidget {
  const _CountdownCell({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontFamily: 'Outfit',
              color: palette.primary,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
