import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme_spec.dart';

const appearanceThemeKey = 'app_theme_id';
const appearanceModeKey = 'theme_mode';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw StateError(
    'sharedPreferencesProvider deve ser sobrescrito no ProviderScope raiz.',
  );
});

class AppAppearance {
  const AppAppearance({required this.themeId, required this.mode});

  final AppThemeId themeId;
  final ThemeMode mode;

  AppThemeSpec get spec => AppThemeCatalog.byId(themeId);

  AppAppearance copyWith({AppThemeId? themeId, ThemeMode? mode}) {
    return AppAppearance(
      themeId: themeId ?? this.themeId,
      mode: mode ?? this.mode,
    );
  }
}

class AppearanceController extends StateNotifier<AppAppearance> {
  AppearanceController(this._preferences) : super(_restore(_preferences));

  final SharedPreferences _preferences;

  static AppAppearance _restore(SharedPreferences preferences) {
    final id = AppThemeId.values.firstWhere(
      (value) => value.name == preferences.getString(appearanceThemeKey),
      orElse: () => AppThemeId.original,
    );
    final mode = switch (preferences.getString(appearanceModeKey)) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
    return AppAppearance(themeId: id, mode: mode);
  }

  Future<void> selectTheme(AppThemeId id) async {
    final spec = AppThemeCatalog.byId(id);
    final nextMode = spec.applyPreferredMode
        ? (spec.preferredBrightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light)
        : state.mode;
    state = AppAppearance(themeId: id, mode: nextMode);
    await _preferences.setString(appearanceThemeKey, id.name);
    await _preferences.setString(appearanceModeKey, nextMode.name);
  }

  Future<void> setMode(ThemeMode mode) async {
    if (state.mode == mode) return;
    state = state.copyWith(mode: mode);
    await _preferences.setString(appearanceModeKey, mode.name);
  }
}

final appearanceProvider =
    StateNotifierProvider<AppearanceController, AppAppearance>((ref) {
      return AppearanceController(ref.watch(sharedPreferencesProvider));
    });

final themeModeProvider = Provider<ThemeMode>((ref) {
  return ref.watch(appearanceProvider).mode;
});
