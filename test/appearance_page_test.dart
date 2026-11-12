import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:halmex/core/providers/appearance_providers.dart';
import 'package:halmex/core/theme/app_theme_spec.dart';
import 'package:halmex/features/appearance/presentation/appearance_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('página lista os seis temas e troca instantaneamente', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) {
            final appearance = ref.watch(appearanceProvider);
            final spec = appearance.spec;
            return MaterialApp(
              theme: spec.theme(Brightness.light),
              darkTheme: spec.theme(Brightness.dark),
              themeMode: appearance.mode,
              home: const AppearancePage(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final spec in AppThemeCatalog.all) {
      expect(find.text(spec.name), findsOneWidget);
    }

    await tester.tap(find.text('Ocean Blue'));
    await tester.pumpAndSettle();

    expect(container.read(appearanceProvider).themeId, AppThemeId.oceanBlue);
    expect(container.read(appearanceProvider).mode, ThemeMode.light);

    final context = tester.element(find.byType(AppearancePage));
    expect(
      Theme.of(context).colorScheme.primary,
      AppThemeCatalog.byId(AppThemeId.oceanBlue).light.primary,
    );

    await tester.ensureVisible(find.text('Preto e Dourado'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preto e Dourado'));
    await tester.pumpAndSettle();

    expect(container.read(appearanceProvider).themeId, AppThemeId.blackGold);
    expect(container.read(appearanceProvider).mode, ThemeMode.dark);
  });
}
