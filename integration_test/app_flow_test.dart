import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:halmex/main.dart' as app;
import 'package:halmex/shared/widgets/filter_pill.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitForAsync(WidgetTester tester) async {
    await Future<void>.delayed(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  testWidgets('fluxo demo: login, dashboard e fornecedores VIP', (
    tester,
  ) async {
    app.main();
    await waitForAsync(tester);

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), 'teste@halmex.app');
    await tester.enterText(fields.at(1), '123456');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar'));
    await waitForAsync(tester);

    expect(find.textContaining('Boa tarde'), findsWidgets);

    await tester.tap(find.byTooltip('Abrir menu'));
    await tester.pumpAndSettle();

    final drawerScroll = find
        .descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Fornecedores VIP'),
      200,
      scrollable: drawerScroll,
    );
    await tester.tap(find.text('Fornecedores VIP'));
    await waitForAsync(tester);

    expect(find.text('Grupo VIP de iPhones'), findsOneWidget);
    expect(find.text('Entrar no grupo VIP'), findsOneWidget);
    expect(find.text('Rayane Golden Atacado'), findsOneWidget);
    expect(find.text('Página 1 de 2'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterPill, 'SP'));
    await tester.pumpAndSettle();

    expect(find.text('Rayane Golden Atacado'), findsNothing);
    expect(find.text('Ramon Ultra Phone'), findsOneWidget);
    expect(find.text('Melk Imports'), findsOneWidget);
    expect(find.text('Mostrando 1–3 de 3 fornecedores'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterPill, 'Todos'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Próxima página'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Próxima página'));
    await tester.pumpAndSettle();

    expect(find.text('Página 2 de 2'), findsOneWidget);
    expect(find.text('Raphael LCI'), findsOneWidget);

    Future<void> navigateTo(String label) async {
      await tester.tap(find.byTooltip('Abrir menu'));
      await tester.pumpAndSettle();
      final drawer = find.byType(Drawer);
      final scrollable = find
          .descendant(of: drawer, matching: find.byType(Scrollable))
          .first;
      final target = find.descendant(of: drawer, matching: find.text(label));
      await tester.scrollUntilVisible(target, 220, scrollable: scrollable);
      await tester.tap(target);
      await waitForAsync(tester);
    }

    await navigateTo('Produtos');
    expect(find.text('Produtos'), findsWidgets);

    await navigateTo('Vendas');
    expect(find.text('Vendas'), findsWidgets);

    await navigateTo('Fiado');
    expect(find.text('Fiado'), findsWidgets);

    await navigateTo('Garantias');
    expect(find.text('Garantias'), findsWidgets);

    await navigateTo('Documentos');
    expect(find.text('Documentos'), findsWidgets);

    await navigateTo('Marketplace');
    expect(find.text('Marketplace de revendedores'), findsWidgets);

    await navigateTo('Academy');
    expect(find.text('Academy'), findsWidgets);

    await navigateTo('Minha loja');
    expect(find.text('Minha loja'), findsWidgets);

    await navigateTo('Calculadora');
    expect(find.text('Calculadora'), findsWidgets);

    await navigateTo('Validador de IMEI');
    expect(find.text('Validador de IMEI'), findsWidgets);
  });
}
