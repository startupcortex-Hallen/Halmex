import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/utils/image_url.dart';

class RemoteImage extends StatelessWidget {
  const RemoteImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.placeholder,
  });

  final String? url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? placeholder;

  @override
  Widget build(BuildContext context) {
    final value = url?.trim() ?? '';
    if (value.isEmpty) {
      return SizedBox(
        width: width,
        height: height,
        child:
            placeholder ??
            Icon(
              LucideIcons.image,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      );
    }
    final fallback = SizedBox(
      width: width,
      height: height,
      child: placeholder ?? const Icon(LucideIcons.imageOff),
    );
    if (value.startsWith('data:image/')) {
      try {
        return Image.memory(
          base64Decode(value.split(',').last),
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (_, __, ___) => fallback,
        );
      } on FormatException {
        return fallback;
      }
    }
    return Image.network(
      resolveImageUrl(value),
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}
