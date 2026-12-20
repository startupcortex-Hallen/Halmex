import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:halmex/core/models/vip_supplier.dart';
import 'package:halmex/core/providers/app_providers.dart';
import 'package:halmex/core/theme/app_theme_spec.dart';
import 'package:halmex/features/marketplace/presentation/marketplace_offers_page.dart';

void main() {
  testWidgets('marketplace lista curso/comunidade e lista de fornecedores', (
    tester,
  ) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        vipSupplierDirectoryProvider.overrideWith(
          (ref) async => const VipSupplierDirectory(
            settings: VipSupplierSettings(priceCents: 10700),
            suppliers: [],
            hasAccess: false,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppThemeCatalog.originalTheme.theme(Brightness.dark),
          home: const Scaffold(body: MarketplaceOffersPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Curso + Comunidade'), findsOneWidget);
    expect(find.textContaining('37,00'), findsWidgets);
    expect(find.text('Lista VIP de Fornecedores'), findsOneWidget);
    expect(find.textContaining('107,00'), findsWidgets);
  });
}
