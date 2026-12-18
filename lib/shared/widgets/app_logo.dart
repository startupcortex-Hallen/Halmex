import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_palette.dart';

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
            _LogoWordmark(height: height),
          ],
        ],
      ),
    );
  }
}

class AppBrandLogo extends StatelessWidget {
  const AppBrandLogo({super.key, this.height = 156});

  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    final decodeWidth = (height * ratio * 1.04).round();
    return Semantics(
      label: AppConfig.brandName,
      image: true,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(height * 0.14),
          boxShadow: [
            BoxShadow(
              color: palette.primary.withValues(alpha: 0.22),
              blurRadius: height * 0.28,
              offset: Offset(0, height * 0.08),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(height * 0.14),
          child: Image.asset(
            'assets/brand/halmex_lockup.png',
            height: height,
            fit: BoxFit.contain,
            cacheWidth: decodeWidth,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }
}

class _LogoMark extends StatelessWidget {
  const _LogoMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = BorderRadius.circular(size * 0.22);
    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    final decodeWidth = (size * ratio).round();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: palette.primary.withValues(alpha: 0.22),
            blurRadius: size * 0.5,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          'assets/images/halmex_mark.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: decodeWidth,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}

class _LogoWordmark extends StatelessWidget {
  const _LogoWordmark({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final name = AppConfig.brandName;
    final highlight = name.toUpperCase().endsWith('X');
    final base = highlight ? name.substring(0, name.length - 1) : name;
    return Text.rich(
      TextSpan(
        text: base,
        children: [
          if (highlight)
            TextSpan(
              text: name.substring(name.length - 1),
              style: TextStyle(color: context.palette.primary),
            ),
        ],
      ),
      style: TextStyle(
        fontFamily: 'Sora',
        fontSize: height * 0.62,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}
