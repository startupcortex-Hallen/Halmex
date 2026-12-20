import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/negotiation_target.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/negotiation_badge.dart';
import '../../../shared/widgets/remote_image.dart';
import '../../../shared/widgets/status_badge.dart';
import 'negotiation_widgets.dart';

class NegotiationProductView extends StatelessWidget {
  const NegotiationProductView({super.key, required this.target, this.actions});

  final NegotiationTarget target;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final specs = <(IconData, String)>[
      if ((target.brand ?? '').trim().isNotEmpty)
        (LucideIcons.building2, target.brand!.trim()),
      if ((target.model ?? '').trim().isNotEmpty)
        (LucideIcons.smartphone, target.model!.trim()),
      if ((target.storage ?? '').trim().isNotEmpty)
        (LucideIcons.hardDrive, target.storage!.trim()),
      if ((target.ram ?? '').trim().isNotEmpty)
        (LucideIcons.memoryStick, target.ram!.trim()),
      if ((target.batteryHealth ?? '').trim().isNotEmpty)
        (
          LucideIcons.batteryCharging,
          'Bateria ${target.batteryHealth!.trim()}',
        ),
      if (target.dualSim == true) (LucideIcons.smartphone, 'Dual chip'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ProductGallery(images: target.imageUrls),
        const SizedBox(height: AppTokens.space4),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusBadge(
                    label: target.condition,
                    tone: BadgeTone.neutral,
                    compact: true,
                  ),
                  if ((target.category ?? '').trim().isNotEmpty)
                    StatusBadge(
                      label: target.category!.trim(),
                      tone: BadgeTone.info,
                      compact: true,
                    ),
                  NegotiationModeBadge(
                    mode: target.negotiation.mode,
                    hideCashOnly: false,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(target.title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                Formatters.currency(target.priceCents),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontFamily: 'Outfit',
                  color: context.palette.primary,
                ),
              ),
              if (target.description.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  target.description.trim(),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              if (specs.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final spec in specs)
                      _SpecChip(icon: spec.$1, label: spec.$2),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space3),
        AppCard(
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: context.palette.primarySoft,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                ),
                child: Icon(
                  LucideIcons.store,
                  size: 19,
                  color: context.palette.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      target.storeName,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      [
                            if ((target.city ?? '').trim().isNotEmpty)
                              target.city!,
                            if ((target.state ?? '').trim().isNotEmpty)
                              target.state!,
                          ].join(' · ').isEmpty
                          ? 'Loja no Halmex'
                          : [
                              target.city,
                              target.state,
                            ].whereType<String>().join(' · '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (target.isMine)
                const StatusBadge(
                  label: 'Seu anúncio',
                  tone: BadgeTone.info,
                  compact: true,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space3),
        NegotiationPreferencesCard(
          negotiation: target.negotiation,
          targetCategory: target.category,
        ),
        if (actions != null) ...[
          const SizedBox(height: AppTokens.space4),
          actions!,
        ],
      ],
    );
  }
}

class _SpecChip extends StatelessWidget {
  const _SpecChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ProductGallery extends StatefulWidget {
  const _ProductGallery({required this.images});

  final List<String> images;

  @override
  State<_ProductGallery> createState() => _ProductGalleryState();
}

class _ProductGalleryState extends State<_ProductGallery> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final selected = images.isEmpty
        ? null
        : images[_selected.clamp(0, images.length - 1)];
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          child: AspectRatio(
            aspectRatio: 1.55,
            child: selected == null
                ? Container(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    child: const Icon(LucideIcons.smartphone, size: 44),
                  )
                : RemoteImage(url: selected),
          ),
        ),
        if (images.length > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 58,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final isSelected = index == _selected;
                return GestureDetector(
                  onTap: () => setState(() => _selected = index),
                  child: Container(
                    width: 58,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(
                        color: isSelected
                            ? context.palette.primary
                            : Theme.of(context).colorScheme.outlineVariant,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppTokens.radiusXs),
                      child: RemoteImage(url: images[index]),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
