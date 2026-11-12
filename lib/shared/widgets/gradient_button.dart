import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';

class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.loading = false,
    this.expand = false,
    this.height = AppTokens.touchButton,
    this.compact = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;
  final bool expand;
  final double height;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final enabled = onPressed != null && !loading;
    final contentColor = enabled ? palette.onPrimary : palette.textMuted;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: contentColor,
            ),
          )
        else if (icon != null)
          Icon(icon, size: 18, color: contentColor),
        if (loading || icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Sora',
              fontSize: compact ? 13 : 14,
              fontWeight: FontWeight.w700,
              color: contentColor,
            ),
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: AnimatedOpacity(
        duration: AppTokens.durationFast,
        opacity: enabled ? 1 : 0.55,
        child: Container(
          height: height,
          width: expand ? double.infinity : null,
          decoration: BoxDecoration(
            gradient: enabled ? palette.primaryGradient : null,
            color: enabled ? null : palette.surfaceElevated,
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            border: Border.all(
              color: enabled
                  ? palette.primary.withValues(alpha: 0.55)
                  : palette.border,
            ),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: palette.shadow.withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            child: InkWell(
              onTap: enabled ? onPressed : null,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
