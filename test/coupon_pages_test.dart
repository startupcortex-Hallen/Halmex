import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:halmex/core/models/coupon.dart';
import 'package:halmex/core/models/plan.dart';
import 'package:halmex/core/providers/app_providers.dart';
import 'package:halmex/core/providers/coupon_providers.dart';
import 'package:halmex/core/repositories/coupon_repository.dart';
import 'package:halmex/core/theme/app_theme_spec.dart';
import 'package:halmex/features/auth/presentation/coupon_sign_up_page.dart';
import 'package:halmex/features/auth/presentation/sign_up_page.dart';
import 'package:halmex/features/coupons/presentation/coupon_manager_page.dart';
import 'package:halmex/features/coupons/presentation/coupon_redeem_page.dart';
import 'package:halmex/features/subscription/presentation/subscription_lock.dart';

const _plan = Plan(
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
  description: 'Plano mensal',
  checkoutProvider: 'infinitepay',
);

class _FakeCouponRepository implements CouponRepository {
  final List<Coupon> coupons;
  final List<CouponRedemption> redemptions;
  final CouponStats stats;

  _FakeCouponRepository({
    required this.coupons,
    required this.redemptions,
    required this.stats,
  });

  @override
  Future<bool> isAdmin() async => true;

  @override
  Future<CouponPrecheck> precheck({required String code}) async =>
      const CouponPrecheck(valid: true, message: 'Cupom válido!');

  @override
  Future<CouponRedeemResult> redeemCoupon({String? code}) async =>
      const CouponRedeemResult(ok: true);

  @override
  Future<void> cleanupFailedSignup() async {}

  @override
  Future<String> generateCode({String prefix = 'HALMEX'}) async =>
      'HALMEXABC123';

  @override
  Future<List<Coupon>> listCoupons({
    String search = '',
    String status = 'all',
    String? couponId,
  }) async => coupons;

  @override
  Future<CouponStats> getStats() async => stats;

  @override
  Future<List<CouponRedemption>> listRedemptions({
    String search = '',
    String status = 'all',
    String? couponId,
  }) async => redemptions;

  @override
  Future<Coupon> createCoupon({
    required String campaignName,
    String? code,
    required int durationDays,
    required DateTime validFrom,
    required DateTime validUntil,
    required int maxRedemptions,
    String description = '',
  }) async => coupons.first;

  @override
  Future<Coupon> updateCoupon({
    required String couponId,
    String? campaignName,
    String? code,
    int? durationDays,
    DateTime? validFrom,
    DateTime? validUntil,
    int? maxRedemptions,
    String? description,
    String? status,
  }) async => coupons.first;

  @override
  Future<Coupon> setStatus({
    required String couponId,
    required String status,
  }) async => coupons.first;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  testWidgets('cadastro oferece botão para cupom e navega para tela própria', (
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
        plansProvider.overrideWith((ref) async => const [_plan]),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const SignUpPage()),
        GoRoute(
          path: '/sign-up-cupom',
          builder: (context, state) => const Text('Tela cupom'),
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

    expect(find.text('Tenho um cupom de acesso'), findsOneWidget);
    await tester.ensureVisible(find.text('Tenho um cupom de acesso'));
    await tester.tap(find.text('Tenho um cupom de acesso'));
    await tester.pumpAndSettle();
    expect(find.text('Tela cupom'), findsOneWidget);
  });

  testWidgets('tela de cadastro por cupom exibe todos os campos obrigatórios', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeCatalog.originalTheme.theme(Brightness.dark),
        home: const CouponSignUpPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Crie sua loja gratuitamente'), findsOneWidget);
    expect(
      find.text(
        'Utilize seu cupom para começar a experimentar o Halmex sem realizar pagamento agora.',
      ),
      findsOneWidget,
    );
    expect(find.text('Nome completo'), findsOneWidget);
    expect(find.text('Nome da loja'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Senha'), findsOneWidget);
    expect(find.text('Confirmar senha'), findsOneWidget);
    expect(find.text('Código do cupom'), findsOneWidget);
    expect(find.text('Criar minha conta com cupom'), findsOneWidget);

    final button = find.text('Criar minha conta com cupom');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Informe seu nome completo.'), findsOneWidget);
    expect(find.text('Informe o código do cupom.'), findsOneWidget);
  });

  testWidgets('tela de novo cupom valida código e oferece planos', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeCatalog.originalTheme.theme(Brightness.dark),
        home: const CouponRedeemPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tenho outro cupom'), findsOneWidget);
    expect(find.text('Código do cupom'), findsOneWidget);
    expect(find.text('Conhecer os planos e assinar'), findsOneWidget);

    await tester.tap(find.text('Ativar cupom'));
    await tester.pumpAndSettle();
    expect(find.text('Informe o código do cupom.'), findsOneWidget);
  });

  testWidgets('gerenciador bloqueia conta não autorizada', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          couponAdminStatusProvider.overrideWith((ref) async => false),
        ],
        child: MaterialApp(
          theme: AppThemeCatalog.originalTheme.theme(Brightness.dark),
          home: const Scaffold(body: CouponManagerPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gerenciador de Cupons'), findsWidgets);
    expect(find.text('Acesso restrito'), findsWidgets);
    expect(
      find.textContaining('exclusivo para contas autorizadas'),
      findsOneWidget,
    );
  });

  testWidgets('gerenciador autorizado mostra cupons, resgates e conversão', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1300, 2800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final coupon = Coupon(
      id: 'c1',
      campaignName: 'Campanha 3 dias',
      code: 'HALMEX3DIAS',
      durationDays: 3,
      validFrom: now.subtract(const Duration(days: 1)),
      validUntil: now.add(const Duration(days: 30)),
      maxRedemptions: 100,
      redemptionsCount: 10,
      description: 'Presente para amigos',
      status: 'active',
      effectiveStatus: 'active',
      activeGrants: 6,
      expiredGrants: 4,
      convertedCount: 2,
    );
    final redemption = CouponRedemption(
      id: 'r1',
      couponId: 'c1',
      couponCode: 'HALMEX3DIAS',
      campaignName: 'Campanha 3 dias',
      userId: 'u1',
      email: 'cliente@teste.com',
      storeId: 's1',
      storeName: 'Loja do Cliente',
      redeemedAt: now,
      accessStartedAt: now,
      accessExpiresAt: now.add(const Duration(days: 3)),
      durationDays: 3,
      status: 'active',
      convertedToPaid: true,
    );
    final stats = CouponStats(
      totalCoupons: 1,
      activeCoupons: 1,
      totalRedemptions: 10,
      totalPeople: 9,
      activeAccesses: 6,
      expiredAccesses: 4,
      paidConversions: 2,
      stillUsing: 7,
      campaigns: const [
        CouponCampaignStats(
          couponId: 'c1',
          campaignName: 'Campanha 3 dias',
          code: 'HALMEX3DIAS',
          effectiveStatus: 'active',
          redemptions: 10,
          maxRedemptions: 100,
          activeAccesses: 6,
          expiredAccesses: 4,
          paidConversions: 2,
          stillUsing: 7,
        ),
      ],
    );
    final repository = _FakeCouponRepository(
      coupons: [coupon],
      redemptions: [redemption],
      stats: stats,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          couponAdminStatusProvider.overrideWith((ref) async => true),
          couponRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          theme: AppThemeCatalog.originalTheme.theme(Brightness.dark),
          home: const Scaffold(body: CouponManagerPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gerenciador de Cupons'), findsWidgets);
    expect(find.text('Campanha 3 dias'), findsOneWidget);
    expect(find.text('HALMEX3DIAS'), findsOneWidget);
    expect(find.text('10/100 resgates'), findsOneWidget);

    await tester.tap(find.text('Resgates e leads'));
    await tester.pumpAndSettle();
    expect(find.text('Loja do Cliente'), findsOneWidget);
    expect(find.text('cliente@teste.com'), findsOneWidget);
    expect(find.text('PLANO PAGO'), findsWidgets);

    await tester.tap(find.text('Conversão'));
    await tester.pumpAndSettle();
    expect(find.text('Funil de conversão dos cupons'), findsOneWidget);
    expect(find.text('Contrataram plano pago'), findsOneWidget);
  });

  testWidgets('tela de bloqueio mostra aviso de cupom expirado e novo cupom', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        plansProvider.overrideWith((ref) async => const <Plan>[]),
      ],
    );
    addTearDown(container.dispose);

    final expired = Subscription(
      id: 'sub-coupon',
      storeId: 's1',
      planId: 'plan-coupon',
      status: 'expired',
      startedAt: DateTime.now().subtract(const Duration(days: 4)),
      currentPeriodEnd: DateTime.now().subtract(const Duration(days: 1)),
      provider: 'coupon',
      providerSubscriptionId: 'coupon:r1',
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppThemeCatalog.originalTheme.theme(Brightness.dark),
          home: SubscriptionLockScreen(subscription: expired),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Seu período gratuito terminou!'), findsOneWidget);
    expect(
      find.textContaining(
        'escolha um plano ou informe um novo cupom de acesso',
      ),
      findsOneWidget,
    );
    expect(find.text('Conhecer os planos e assinar'), findsOneWidget);
    expect(find.text('Tenho outro cupom'), findsOneWidget);
  });
}
