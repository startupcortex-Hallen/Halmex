import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:halmex/core/models/plan.dart';
import 'package:halmex/core/providers/app_providers.dart';
import 'package:halmex/core/theme/app_theme_spec.dart';
import 'package:halmex/features/auth/presentation/sign_up_page.dart';

const _plan = Plan(
  id: 'plan-mensal',
  slug: 'mensal',
  name: 'Mensal',
  priceCents: 2999,
  cycleMonths: 1,
  limits: PlanLimits(
    searches: 5,
    frequencyMinutes: 60,
    imeiPerMonth: 10,
    aiPerMonth: 30,
    listings: 5,
  ),
  description: 'Plano mensal',
  checkoutProvider: 'infinitepay',
  active: true,
);

void main() {
  testWidgets('cadastro oferece somente InfinitePay como pagamento', (
    tester,
  ) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        plansProvider.overrideWith((ref) async => const [_plan]),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const SignUpPage(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppThemeCatalog.originalTheme.theme(Brightness.dark),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('InfinitePay'), findsOneWidget);
    expect(find.textContaining('Mercado Pago'), findsNothing);
    expect(find.textContaining('Kiwify'), findsNothing);
    expect(find.textContaining('com InfinitePay'), findsOneWidget);
    expect(find.text('Criar senha'), findsOneWidget);
    expect(find.text('Confirmar senha'), findsOneWidget);
    expect(find.text('Nome da loja'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
  });
}
