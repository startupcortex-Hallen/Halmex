import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_theme_spec.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/section_label.dart';

class AppearancePage extends ConsumerWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);
    final theme = Theme.of(context);
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            title: 'Personalizar aparência',
            subtitle:
                'Escolha a identidade visual do aplicativo. A mudança é aplicada na hora.',
          ),
          const SizedBox(height: AppTokens.space4),
          const SectionLabel(
            label: 'Tema do aplicativo',
            icon: LucideIcons.palette,
          ),
          const SizedBox(height: AppTokens.space3),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 1120
                  ? 3
                  : constraints.maxWidth >= 680
                  ? 2
                  : 1;
              const gap = AppTokens.space4;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final spec in AppThemeCatalog.all)
                    SizedBox(
                      width: width,
                      child: _ThemeCard(
                        spec: spec,
                        selected: spec.id == appearance.themeId,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref
                              .read(appearanceProvider.notifier)
                              .selectTheme(spec.id);
                        },
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppTokens.space6),
          const SectionLabel(
            label: 'Modo de exibição',
            icon: LucideIcons.sunMoon,
          ),
          const SizedBox(height: AppTokens.space3),
          AppCard(
            gradient: false,
            padding: const EdgeInsets.all(AppTokens.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Claro, escuro ou automático',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Ao escolher um tema, o modo recomendado é aplicado automaticamente. Você pode ajustar depois.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppTokens.space4),
                Wrap(
                  spacing: AppTokens.space2,
                  runSpacing: AppTokens.space2,
                  children: [
                    _ModeChip(
                      icon: LucideIcons.sun,
                      label: 'Claro',
                      selected: appearance.mode == ThemeMode.light,
                      onTap: () => ref
                          .read(appearanceProvider.notifier)
                          .setMode(ThemeMode.light),
                    ),
                    _ModeChip(
                      icon: LucideIcons.moon,
                      label: 'Escuro',
                      selected: appearance.mode == ThemeMode.dark,
                      onTap: () => ref
                          .read(appearanceProvider.notifier)
                          .setMode(ThemeMode.dark),
                    ),
                    _ModeChip(
                      icon: LucideIcons.smartphone,
                      label: 'Sistema',
                      selected: appearance.mode == ThemeMode.system,
                      onTap: () => ref
                          .read(appearanceProvider.notifier)
                          .setMode(ThemeMode.system),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                LucideIcons.checkCircle2,
                size: 15,
                color: context.palette.success,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sua preferência é salva no dispositivo e restaurada automaticamente ao abrir o aplicativo.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final AppThemeSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final preview = spec.palette(spec.preferredBrightness);
    final borderColor = selected ? palette.primary : palette.border;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Tema ${spec.name}. ${spec.description}',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          child: AnimatedContainer(
            duration: AppTokens.durationBase,
            curve: AppTokens.curveStandard,
            padding: const EdgeInsets.all(AppTokens.space3),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(color: borderColor, width: selected ? 2 : 1),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: palette.primary.withValues(alpha: 0.18),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            spec.name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            spec.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedSwitcher(
                      duration: AppTokens.durationFast,
                      child: selected
                          ? Container(
                              key: const ValueKey('selected'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: palette.primarySoft,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: palette.primary.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.check,
                                    size: 11,
                                    color: palette.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Em uso',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: palette.primary,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Container(
                              key: const ValueKey('empty'),
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: palette.borderStrong),
                              ),
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space3),
                ExcludeSemantics(child: _ThemePreview(palette: preview)),
                const SizedBox(height: AppTokens.space3),
                ExcludeSemantics(
                  child: Row(
                    children: [
                      _Swatch(label: 'Primária', color: preview.primary),
                      _Swatch(label: 'Secundária', color: preview.secondary),
                      _Swatch(label: 'Fundo', color: preview.background),
                      _Swatch(label: 'Superfície', color: preview.surface),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemePreview extends StatelessWidget {
  const _ThemePreview({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 148,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: palette.backgroundGradient,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            color: palette.surfaceAlt,
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    gradient: palette.primaryGradient,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 12),
                _MiniLine(color: palette.primary, width: 18),
                const SizedBox(height: 7),
                _MiniLine(color: palette.textMuted, width: 16),
                const SizedBox(height: 7),
                _MiniLine(color: palette.textMuted, width: 14),
                const SizedBox(height: 7),
                _MiniLine(color: palette.textMuted, width: 17),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _MiniLine(
                          color: palette.textPrimary,
                          width: 58,
                          height: 6,
                        ),
                      ),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: palette.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: palette.cardGradient,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: palette.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _MiniLine(
                            color: palette.textPrimary,
                            width: 70,
                            height: 5,
                          ),
                          const SizedBox(height: 5),
                          _MiniLine(
                            color: palette.textMuted,
                            width: 104,
                            height: 3,
                          ),
                          const Spacer(),
                          Row(
                            children: [
                              Container(
                                width: 52,
                                height: 16,
                                decoration: BoxDecoration(
                                  gradient: palette.primaryGradient,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                alignment: Alignment.center,
                                child: Container(
                                  width: 24,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: palette.onPrimary,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Container(
                                width: 34,
                                height: 16,
                                decoration: BoxDecoration(
                                  color: palette.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: palette.border),
                                ),
                                alignment: Alignment.center,
                                child: Container(
                                  width: 16,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: palette.textSecondary,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.successSoft,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: palette.success.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                ),
                                child: Container(
                                  width: 14,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: palette.success,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniLine extends StatelessWidget {
  const _MiniLine({required this.color, required this.width, this.height = 4});

  final Color color;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: context.palette.borderStrong.withValues(alpha: 0.6),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(fontSize: 9, letterSpacing: 0),
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Modo $label',
      child: Material(
        color: selected ? palette.primarySoft : palette.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTokens.touchMin),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(
                color: selected
                    ? palette.primary.withValues(alpha: 0.45)
                    : palette.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? palette.primary : palette.textSecondary,
                ),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: selected ? palette.primary : palette.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
