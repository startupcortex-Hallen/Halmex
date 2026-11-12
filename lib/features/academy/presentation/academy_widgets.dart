import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/academy.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/image_url.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/status_badge.dart';

class AcademyCover extends StatelessWidget {
  const AcademyCover({
    super.key,
    this.url,
    this.overlay,
    this.aspectRatio = 16 / 9,
    this.icon = LucideIcons.graduationCap,
    this.borderRadius,
  });

  final String? url;
  final Widget? overlay;
  final double aspectRatio;
  final IconData icon;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = borderRadius ?? BorderRadius.circular(AppTokens.radiusMd);
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (url != null && url!.trim().isNotEmpty)
              CachedNetworkImage(
                imageUrl: resolveImageUrl(url),
                fit: BoxFit.cover,
                placeholder: (context, _) => _fallback(context),
                errorWidget: (context, _, __) => _fallback(context),
              )
            else
              _fallback(context),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      palette.isDark
                          ? Colors.black.withValues(alpha: 0.55)
                          : Colors.black.withValues(alpha: 0.35),
                    ],
                  ),
                ),
              ),
            ),
            if (overlay != null) Positioned.fill(child: overlay!),
          ],
        ),
      ),
    );
  }

  Widget _fallback(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: palette.primaryGradient),
      child: Center(
        child: Icon(
          icon,
          size: 44,
          color: palette.onPrimary.withValues(alpha: 0.9),
        ),
      ),
    );
  }
}

class AcademyRating extends StatelessWidget {
  const AcademyRating({
    super.key,
    required this.rating,
    this.count,
    this.compact = false,
  });

  final double rating;
  final int? count;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textStyle = TextStyle(
      fontFamily: 'Sora',
      fontSize: compact ? 10 : 12,
      fontWeight: FontWeight.w700,
      color: palette.textSecondary,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(LucideIcons.star, size: compact ? 12 : 14, color: palette.warning),
        const SizedBox(width: 4),
        Text(
          rating <= 0 ? 'Novo' : rating.toStringAsFixed(1).replaceAll('.', ','),
          style: textStyle,
        ),
        if (count != null && count! > 0) ...[
          const SizedBox(width: 3),
          Text('($count)', style: textStyle.copyWith(color: palette.textMuted)),
        ],
      ],
    );
  }
}

class AcademyPriceTag extends StatelessWidget {
  const AcademyPriceTag({
    super.key,
    required this.course,
    this.compact = false,
  });

  final AcademyCourse course;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (course.isFree || course.priceCents <= 0) {
      return StatusBadge(
        label: 'GRÁTIS',
        tone: BadgeTone.success,
        compact: compact,
        icon: LucideIcons.sparkles,
      );
    }
    return Text(
      Formatters.currency(course.priceCents),
      style: TextStyle(
        fontFamily: 'Outfit',
        fontSize: compact ? 16 : 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: palette.textPrimary,
      ),
    );
  }
}

class AcademyCourseCard extends StatelessWidget {
  const AcademyCourseCard({
    super.key,
    required this.course,
    this.onTap,
    this.onFavorite,
    this.progress,
    this.compact = false,
  });

  final AcademyCourse course;
  final VoidCallback? onTap;
  final VoidCallback? onFavorite;
  final double? progress;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      semanticLabel: 'Curso ${course.title}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              AcademyCover(
                url: course.coverUrl,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppTokens.radiusMd),
                ),
              ),
              Positioned(
                left: 10,
                top: 10,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (course.featured)
                      const StatusBadge(
                        label: 'DESTAQUE',
                        tone: BadgeTone.warning,
                        compact: true,
                        icon: LucideIcons.sparkles,
                      ),
                    if (course.isFree)
                      const StatusBadge(
                        label: 'GRÁTIS',
                        tone: BadgeTone.success,
                        compact: true,
                      ),
                  ],
                ),
              ),
              if (onFavorite != null)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Material(
                    color: palette.surface.withValues(alpha: 0.86),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onFavorite,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Icon(
                          course.isFavorite
                              ? LucideIcons.heart
                              : LucideIcons.heart,
                          size: 16,
                          color: course.isFavorite
                              ? palette.danger
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Row(
                  children: [
                    _GlassTag(
                      icon: LucideIcons.bookOpen,
                      label: '${course.lessonsCount} aulas',
                    ),
                    const SizedBox(width: 6),
                    _GlassTag(
                      icon: LucideIcons.clock,
                      label: course.durationLabel,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.all(
              compact ? AppTokens.space3 : AppTokens.space4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((course.categoryName ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      course.categoryName!.toUpperCase(),
                      style: TextStyle(
                        fontFamily: 'Sora',
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: palette.primary,
                      ),
                    ),
                  ),
                Text(
                  course.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: compact ? 14 : 15,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    color: palette.textPrimary,
                  ),
                ),
                if (!compact && course.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    course.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 12,
                      height: 1.4,
                      color: palette.textMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        course.instructorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Sora',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    AcademyRating(
                      rating: course.ratingAverage,
                      count: course.ratingCount,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    AcademyPriceTag(course: course, compact: true),
                    const Spacer(),
                    Text(
                      academyLevelLabel(course.level),
                      style: TextStyle(
                        fontFamily: 'Sora',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
                if (progress != null) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progress!.clamp(0, 1),
                      minHeight: 5,
                      backgroundColor: palette.border,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        palette.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${(progress! * 100).round()}% concluído',
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: palette.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassTag extends StatelessWidget {
  const _GlassTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Sora',
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class AcademySectionHeader extends StatelessWidget {
  const AcademySectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: palette.primarySoft,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            ),
            child: Icon(icon, size: 18, color: palette.primary),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Sora',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 12,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class AcademyDemoBadge extends StatelessWidget {
  const AcademyDemoBadge({super.key, this.label = 'Pagamento simulado'});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.warningSoft,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: palette.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.info, size: 14, color: palette.warning),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Sora',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: palette.warning,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
