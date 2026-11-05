import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.compact = false, this.height = 32});

  final bool compact;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppConfig.brandName,
      image: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LogoMark(size: height),
          if (!compact) ...[
            const SizedBox(width: 10),
            Text(
              AppConfig.brandName,
              style: TextStyle(
                fontFamily: 'Sora',
                fontSize: height * 0.62,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LogoMark extends StatelessWidget {
  const _LogoMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppColors.primaryButtonGradient,
        borderRadius: BorderRadius.circular(size * 0.26),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.22),
            blurRadius: size * 0.5,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _LogoPainter(),
        child: SizedBox.expand(),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.11
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(size.width * 0.30, size.height * 0.70)
      ..cubicTo(
        size.width * 0.12,
        size.height * 0.56,
        size.width * 0.20,
        size.height * 0.24,
        size.width * 0.48,
        size.height * 0.28,
      )
      ..cubicTo(
        size.width * 0.74,
        size.height * 0.32,
        size.width * 0.86,
        size.height * 0.54,
        size.width * 0.66,
        size.height * 0.72,
      )
      ..cubicTo(
        size.width * 0.52,
        size.height * 0.84,
        size.width * 0.34,
        size.height * 0.82,
        size.width * 0.30,
        size.height * 0.70,
      );
    canvas.drawPath(path, paint);

    final inner = Path()
      ..moveTo(size.width * 0.40, size.height * 0.48)
      ..lineTo(size.width * 0.52, size.height * 0.62)
      ..lineTo(size.width * 0.70, size.height * 0.38);
    canvas.drawPath(inner, paint..strokeWidth = size.width * 0.09);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
