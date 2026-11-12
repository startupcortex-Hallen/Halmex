import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:halmex/core/providers/appearance_providers.dart';
import 'package:halmex/core/theme/app_palette.dart';
import 'package:halmex/core/theme/app_theme_spec.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('catálogo contém os seis temas completos e únicos', () {
    expect(AppThemeCatalog.all, hasLength(6));
    expect(AppThemeCatalog.all.map((spec) => spec.id).toSet(), hasLength(6));
    expect(AppThemeCatalog.all.map((spec) => spec.name).toSet(), hasLength(6));
  });

  test('cada tema registra AppPalette no ThemeData', () {
    for (final spec in AppThemeCatalog.all) {
      for (final brightness in Brightness.values) {
        final theme = spec.theme(brightness);
        final palette = theme.extension<AppPalette>();
        expect(palette, isNotNull, reason: '${spec.name} $brightness');
        expect(palette!.brightness, brightness);
        expect(theme.brightness, brightness);
        expect(theme.scaffoldBackgroundColor, palette.background);
        expect(theme.colorScheme.primary, palette.primary);
        expect(theme.colorScheme.surface, palette.surface);
      }
    }
  });

  test('textos e botões dos novos temas têm contraste adequado', () {
    for (final spec in AppThemeCatalog.all) {
      if (spec.id == AppThemeId.original) continue;
      for (final palette in [spec.light, spec.dark]) {
        final reason = '${spec.name} ${palette.brightness}';
        expect(
          _contrast(palette.textPrimary, palette.background),
          greaterThanOrEqualTo(4.5),
          reason: 'texto principal $reason',
        );
        expect(
          _contrast(palette.textSecondary, palette.background),
          greaterThanOrEqualTo(4.5),
          reason: 'texto secundário $reason',
        );
        expect(
          _contrast(palette.textMuted, palette.background),
          greaterThanOrEqualTo(4.5),
          reason: 'texto suave $reason',
        );
        expect(
          _contrast(palette.onPrimary, palette.primary),
          greaterThanOrEqualTo(4.5),
          reason: 'botão primário $reason',
        );
      }
    }
  });

  test('persistência restaura tema e modo salvos', () async {
    SharedPreferences.setMockInitialValues({
      appearanceThemeKey: AppThemeId.forestGreen.name,
      appearanceModeKey: ThemeMode.light.name,
    });
    final preferences = await SharedPreferences.getInstance();
    final controller = AppearanceController(preferences);

    expect(controller.state.themeId, AppThemeId.forestGreen);
    expect(controller.state.mode, ThemeMode.light);

    await controller.selectTheme(AppThemeId.blackGold);
    expect(controller.state.themeId, AppThemeId.blackGold);
    expect(controller.state.mode, ThemeMode.dark);

    final restored = AppearanceController(preferences);
    expect(restored.state.themeId, AppThemeId.blackGold);
    expect(restored.state.mode, ThemeMode.dark);
  });

  test('tema original preserva o modo atual', () async {
    SharedPreferences.setMockInitialValues({
      appearanceThemeKey: AppThemeId.cleanLight.name,
      appearanceModeKey: ThemeMode.light.name,
    });
    final preferences = await SharedPreferences.getInstance();
    final controller = AppearanceController(preferences);
    expect(controller.state.mode, ThemeMode.light);

    await controller.selectTheme(AppThemeId.original);
    expect(controller.state.themeId, AppThemeId.original);
    expect(controller.state.mode, ThemeMode.light);
  });
}

double _contrast(Color foreground, Color background) {
  final first = foreground.computeLuminance();
  final second = background.computeLuminance();
  final lighter = first > second ? first : second;
  final darker = first > second ? second : first;
  return (lighter + 0.05) / (darker + 0.05);
}
