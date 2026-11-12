import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/image_url.dart';

class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    this.url,
    this.size = 56,
    this.radius = AppTokens.radiusSm,
  });

  final String? url;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final value = url?.trim() ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: value.isEmpty
            ? Icon(
                LucideIcons.smartphone,
                size: size * 0.4,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              )
            : value.startsWith('data:image/')
            ? _memoryImage(value, size)
            : CachedNetworkImage(
                imageUrl: resolveImageUrl(value),
                fit: BoxFit.cover,
                placeholder: (_, __) => Center(
                  child: SizedBox(
                    width: size * 0.3,
                    height: size * 0.3,
                    child: const CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
                errorWidget: (_, __, ___) => Icon(
                  LucideIcons.imageOff,
                  size: size * 0.4,
                  color: context.palette.danger,
                ),
              ),
      ),
    );
  }
}

Widget _memoryImage(String value, double size) {
  try {
    return Image.memory(
      base64Decode(value.split(',').last),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) =>
          Icon(LucideIcons.imageOff, size: size * 0.4),
    );
  } on FormatException {
    return Icon(LucideIcons.imageOff, size: size * 0.4);
  }
}
