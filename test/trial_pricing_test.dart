import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:halmex/core/models/plan.dart';
import 'package:halmex/core/providers/app_providers.dart';
import 'package:halmex/core/theme/app_theme_spec.dart';
import 'package:halmex/features/auth/presentation/sign_up_page.dart';
import 'package:halmex/features/subscription/presentation/trial_dialogs.dart';

const _plans = [
  Plan(
    id: 'plan-mensal',
    slug: 'mensal',
    name: 'Mensal',
    priceCents: 2000,
    cycleMonths: 1,
    limits: PlanLimits(
      searches: 5,
      frequencyMinutes: 60,
      imeiPerMonth: 10,
      aiPerMonth: 30,
      listings: 5,
    ),
    description: 'Flexibilidade total.',
    checkoutProvider: 'infinitepay',
  ),
  Plan(
    id: 'plan-trimestral',
    slug: 'trimestral',
    name: 'Trimestral',
    priceCents: 5000,
    compareAtPriceCents: 6000,
    cycleMonths: 3,
    limits: PlanLimits(
      searches: 10,
      frequencyMinutes: 30,
      imeiPerMonth: 30,
      aiPerMonth: 100,
      listings: 10,
    ),
    description: 'Promoção de R\$ 10.',
    checkoutProvider: 'infinitepay',
  ),
  Plan(
    id: 'plan-anual',
    slug: 'anual',
    name: 'Anual',
    priceCents: 19200,
    compareAtPriceCents: 24000,
    cycleMonths: 12,
    limits: PlanLimits(
      searches: 20,
      frequencyMinutes: 15,
      imeiPerMonth: 100,
      aiPerMonth: 300,
      listings: 20,
    ),
    description: '20% de desconto.',
    checkoutProvider: 'infinitepay',
    popular: true,
  ),
];

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  testWidgets('cadastro permite alternar para o teste gratis de 3 dias', (
    tester,
  ) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tester.view.physicalSize = const Size(900, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        plansProvider.overrideWith((ref) async => _plans),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const SignUpPage()),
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

    expect(find.text('Teste grátis por 3 dias'), findsOneWidget);
    expect(find.textContaining('192,00'), findsWidgets);
    expect(find.textContaining('com InfinitePay'), findsOneWidget);

    await tester.tap(find.text('Teste grátis por 3 dias'));
    await tester.pumpAndSettle();

    expect(find.text('Começar teste grátis de 3 dias'), findsOneWidget);
    expect(find.textContaining('com InfinitePay'), findsNothing);
  });

  testWidgets('dialog do teste gratis mostra data final e contagem', (
    tester,
  ) async {
    final end = DateTime.now().add(const Duration(days: 2, hours: 3));
    final subscription = Subscription(
      id: 'sub-trial',
      storeId: 'store-1',
      planId: 'plan-trial',
      status: 'trialing',
      startedAt: DateTime.now().subtract(const Duration(hours: 21)),
      currentPeriodEnd: end,
      trialEndsAt: end,
      provider: 'trial',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeCatalog.originalTheme.theme(Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showTrialStatusDialog(
                  context: context,
                  subscription: subscription,
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    expect(find.text('Aproveite seus 3 dias grátis'), findsOneWidget);
    expect(find.textContaining('termina em'), findsOneWidget);
    expect(find.text('Ver planos'), findsOneWidget);
    expect(find.text('Continuar testando'), findsOneWidget);
  });
}
