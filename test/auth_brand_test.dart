import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:halmex/core/providers/appearance_providers.dart';
import 'package:halmex/features/auth/presentation/auth_shell.dart';

void main() {
  testWidgets('login e criação usam a arte completa da marca', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tester.view.physicalSize = const Size(430, 1600);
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
              home: const AuthShell(child: SizedBox(height: 120)),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final logo = tester.widget<Image>(find.byType(Image));
    final provider = logo.image is ResizeImage
        ? (logo.image as ResizeImage).imageProvider
        : logo.image;
    expect(
      (provider as AssetImage).assetName,
      'assets/brand/halmex_lockup.png',
    );
  });
}
