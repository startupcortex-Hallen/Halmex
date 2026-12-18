import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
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

    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final cacheWidth = width != null && width!.isFinite && width! > 0
        ? (width! * dpr).round()
        : null;
    final cacheHeight = height != null && height!.isFinite && height! > 0
        ? (height! * dpr).round()
        : null;

    return CachedNetworkImage(
      imageUrl: resolveImageUrl(value),
      fit: fit,
      width: width,
      height: height,
      memCacheWidth: cacheWidth,
      memCacheHeight: cacheHeight,
      fadeInDuration: const Duration(milliseconds: 120),
      placeholder: (_, __) =>
          placeholder ?? SizedBox(width: width, height: height),
      errorWidget: (_, __, ___) => fallback,
    );
  }
}
