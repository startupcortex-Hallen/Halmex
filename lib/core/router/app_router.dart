import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/academy/presentation/academy_admin_page.dart';
import '../../features/academy/presentation/academy_catalog_page.dart';
import '../../features/academy/presentation/academy_certificate_verify_page.dart';
import '../../features/academy/presentation/academy_certificates_page.dart';
import '../../features/academy/presentation/academy_checkout_page.dart';
import '../../features/academy/presentation/academy_home_page.dart';
import '../../features/academy/presentation/course_detail_page.dart';
import '../../features/academy/presentation/course_player_page.dart';
import '../../features/academy/presentation/my_courses_page.dart';
import '../../features/admin/presentation/admin_page.dart';
import '../../features/admin/presentation/admin_suppliers_page.dart';
import '../../features/ads/presentation/ad_optimizer_form_page.dart';
import '../../features/appearance/presentation/appearance_page.dart';
import '../../features/ads/presentation/ad_optimizer_page.dart';
import '../../features/auth/presentation/coupon_sign_up_page.dart';
import '../../features/auth/presentation/forgot_password_page.dart';
import '../../features/auth/presentation/reset_password_page.dart';
import '../../features/auth/presentation/sign_in_page.dart';
import '../../features/auth/presentation/sign_up_page.dart';
import '../../features/auth/presentation/signup_return_page.dart';
import '../../features/coupons/presentation/coupon_manager_page.dart';
import '../../features/coupons/presentation/coupon_redeem_page.dart';
import '../../features/calculator/presentation/calculator_page.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/documents/presentation/documents_page.dart';
import '../../features/fiado/presentation/fiado_form_page.dart';
import '../../features/fiado/presentation/fiado_page.dart';
import '../../features/help/presentation/como_usar_page.dart';
import '../../features/help/presentation/privacy_page.dart';
import '../../features/help/presentation/terms_page.dart';
import '../../features/imei/presentation/imei_history_page.dart';
import '../../features/imei/presentation/imei_validator_page.dart';
import '../../features/marketplace/presentation/marketplace_offers_page.dart';
import '../../features/marketplace/presentation/marketplace_page.dart';
import '../../features/marketplace/presentation/marketplace_product_page.dart';
import '../../features/negotiations/presentation/counter_proposal_page.dart';
import '../../features/negotiations/presentation/proposal_detail_page.dart';
import '../../features/negotiations/presentation/proposal_form_page.dart';
import '../../features/negotiations/presentation/proposals_page.dart';
import '../../features/products/presentation/product_form_page.dart';
import '../../features/products/presentation/products_page.dart';
import '../../features/radar/presentation/monitoring_page.dart';
import '../../features/radar/presentation/opportunities_page.dart';
import '../../features/radar/presentation/search_form_page.dart';
import '../../features/radar/presentation/searches_page.dart';
import '../../features/reports/presentation/reports_page.dart';
import '../../features/sales/presentation/sale_form_page.dart';
import '../../features/sales/presentation/sales_page.dart';
import '../../features/service_orders/presentation/service_order_form_page.dart';
import '../../features/service_orders/presentation/service_orders_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/shell/presentation/app_shell.dart';
import '../../features/store/presentation/my_store_page.dart';
import '../../features/store/presentation/public_product_page.dart';
import '../../features/store/presentation/public_store_page.dart';
import '../../features/subscription/presentation/public_plans_page.dart';
import '../../features/subscription/presentation/subscription_page.dart';
import '../../features/suppliers/presentation/vip_suppliers_page.dart';
import '../../features/warranties/presentation/warranties_page.dart';
import '../providers/app_providers.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(
    authControllerProvider.select(
      (state) => (state.isAuthenticated, state.recoveryMode),
    ),
    (_, __) => refresh.value++,
  );
  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final location = state.matchedLocation;
      final isAuthRoute =
          location == '/sign-in' ||
          location == '/sign-up' ||
          location == '/forgot-password';
      final isPublic =
          isAuthRoute ||
          location == '/sign-up-cupom' ||
          location == '/signup-return' ||
          location == '/reset-password' ||
          location == '/planos' ||
          location.startsWith('/loja/') ||
          location.startsWith('/certificado/');
      if (auth.recoveryMode && location != '/reset-password') {
        return '/reset-password';
      }
      if (!auth.isAuthenticated && location == '/reset-password') {
        return '/sign-in';
      }
      if (!auth.isAuthenticated && !isPublic) {
        final from = state.uri.toString();
        if (from.isNotEmpty && from != '/' && !from.startsWith('/sign-in')) {
          return '/sign-in?from=${Uri.encodeQueryComponent(from)}';
        }
        return '/sign-in';
      }
      if (auth.isAuthenticated && isAuthRoute) return '/';
      if (auth.isAuthenticated &&
          (location == '/admin' || location.startsWith('/admin/')) &&
          auth.user?.isPlatformAdmin != true) {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/sign-in',
        builder: (context, state) => const SignInPage(),
      ),
      GoRoute(
        path: '/sign-up',
        builder: (context, state) => const SignUpPage(),
      ),
      GoRoute(
        path: '/sign-up-cupom',
        builder: (context, state) => const CouponSignUpPage(),
      ),
      GoRoute(
        path: '/resgatar-cupom',
        builder: (context, state) => const CouponRedeemPage(),
      ),
      GoRoute(
        path: '/signup-return',
        builder: (context, state) => const SignupReturnPage(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordPage(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => const ResetPasswordPage(),
      ),
      GoRoute(
        path: '/planos',
        builder: (context, state) => const PublicPlansPage(),
      ),
      GoRoute(
        path: '/loja/:slug/produto/:productId',
        builder: (context, state) => PublicProductPage(
          slug: state.pathParameters['slug']!,
          productId: state.pathParameters['productId']!,
        ),
      ),
      GoRoute(
        path: '/loja/:slug',
        builder: (context, state) =>
            PublicStorePage(slug: state.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/certificado/:code',
        builder: (context, state) =>
            AcademyCertificateVerifyPage(code: state.pathParameters['code']!),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const DashboardPage(),
          ),
          GoRoute(path: '/dashboard', redirect: (context, state) => '/'),
          GoRoute(
            path: '/produtos',
            builder: (context, state) => const ProductsPage(),
          ),
          GoRoute(
            path: '/produtos/novo',
            builder: (context, state) => const ProductFormPage(),
          ),
          GoRoute(
            path: '/produtos/editar/:id',
            builder: (context, state) =>
                ProductFormPage(productId: state.pathParameters['id']),
          ),
          GoRoute(
            path: '/vendas',
            builder: (context, state) => const SalesPage(),
          ),
          GoRoute(
            path: '/vendas/nova',
            builder: (context, state) =>
                SaleFormPage(productId: state.uri.queryParameters['produto']),
          ),
          GoRoute(
            path: '/fiado',
            builder: (context, state) => const FiadoPage(),
          ),
          GoRoute(
            path: '/fiado/novo',
            builder: (context, state) => const FiadoFormPage(),
          ),
          GoRoute(
            path: '/ordem-de-servico',
            builder: (context, state) => const ServiceOrdersPage(),
          ),
          GoRoute(
            path: '/ordem-de-servico/nova',
            builder: (context, state) => const ServiceOrderFormPage(),
          ),
          GoRoute(
            path: '/garantias',
            builder: (context, state) => const WarrantiesPage(),
          ),
          GoRoute(
            path: '/documentos',
            builder: (context, state) => const DocumentsPage(),
          ),
          GoRoute(
            path: '/relatorio',
            builder: (context, state) => const ReportsPage(),
          ),
          GoRoute(
            path: '/calculadora',
            builder: (context, state) => const CalculatorPage(),
          ),
          GoRoute(
            path: '/ferramentas/validador-imei',
            builder: (context, state) => const ImeiValidatorPage(),
          ),
          GoRoute(
            path: '/ferramentas/validador-imei/historico',
            builder: (context, state) => const ImeiHistoryPage(),
          ),
          GoRoute(
            path: '/monitoramento',
            builder: (context, state) => const MonitoringPage(),
          ),
          GoRoute(
            path: '/monitoramento/melhores-oportunidades',
            builder: (context, state) => const OpportunitiesPage(best: true),
          ),
          GoRoute(
            path: '/monitoramento/ultimas-oportunidades',
            builder: (context, state) => const OpportunitiesPage(best: false),
          ),
          GoRoute(
            path: '/oportunidades',
            redirect: (context, state) =>
                '/monitoramento/melhores-oportunidades',
          ),
          GoRoute(
            path: '/marketplace',
            builder: (context, state) => const MarketplaceOffersPage(),
          ),
          GoRoute(
            path: '/repasses',
            builder: (context, state) => const MarketplacePage(),
          ),
          GoRoute(
            path: '/repasses/:id',
            builder: (context, state) =>
                MarketplaceProductPage(productId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/propostas',
            builder: (context, state) => const ProposalsPage(),
          ),
          GoRoute(
            path: '/propostas/nova',
            builder: (context, state) => ProposalFormPage(
              productId: state.uri.queryParameters['produto'] ?? '',
            ),
          ),
          GoRoute(
            path: '/propostas/:id/contraproposta',
            builder: (context, state) =>
                CounterProposalPage(proposalId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/propostas/:id',
            builder: (context, state) =>
                ProposalDetailPage(proposalId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/fornecedores',
            builder: (context, state) => const VipSuppliersPage(),
          ),
          GoRoute(
            path: '/buscas-programadas',
            builder: (context, state) => const SearchesPage(),
          ),
          GoRoute(
            path: '/buscas-programadas/nova',
            builder: (context, state) => const SearchFormPage(),
          ),
          GoRoute(
            path: '/buscas-programadas/editar/:id',
            builder: (context, state) =>
                SearchFormPage(searchId: state.pathParameters['id']),
          ),
          GoRoute(
            path: '/buscas-programadas/:id/oportunidades',
            builder: (context, state) => OpportunitiesPage(
              best: true,
              searchId: state.pathParameters['id'],
            ),
          ),
          GoRoute(
            path: '/minha-loja',
            builder: (context, state) => const MyStorePage(),
          ),
          GoRoute(
            path: '/anuncios/otimizar',
            builder: (context, state) => const AdOptimizerPage(),
          ),
          GoRoute(
            path: '/anuncios/otimizar/novo',
            builder: (context, state) => const AdOptimizerFormPage(),
          ),
          GoRoute(
            path: '/assinatura',
            builder: (context, state) => const SubscriptionPage(),
          ),
          GoRoute(
            path: '/configuracoes',
            builder: (context, state) => const SettingsPage(),
          ),
          GoRoute(
            path: '/aparencia',
            builder: (context, state) => const AppearancePage(),
          ),
          GoRoute(
            path: '/cursos',
            builder: (context, state) => const AcademyHomePage(),
          ),
          GoRoute(
            path: '/cursos/catalogo',
            builder: (context, state) => const AcademyCatalogPage(),
          ),
          GoRoute(
            path: '/cursos/meus',
            builder: (context, state) => const MyCoursesPage(),
          ),
          GoRoute(
            path: '/cursos/certificados',
            builder: (context, state) => const AcademyCertificatesPage(),
          ),
          GoRoute(
            path: '/cursos/curso/:slug',
            builder: (context, state) =>
                CourseDetailPage(slug: state.pathParameters['slug']!),
          ),
          GoRoute(
            path: '/cursos/curso/:slug/checkout',
            builder: (context, state) =>
                AcademyCheckoutPage(slug: state.pathParameters['slug']!),
          ),
          GoRoute(
            path: '/cursos/:slug/player',
            builder: (context, state) => CoursePlayerPage(
              slug: state.pathParameters['slug']!,
              lessonId: state.uri.queryParameters['lesson'],
            ),
          ),
          GoRoute(
            path: '/admin/cupons',
            builder: (context, state) => const CouponManagerPage(),
          ),
          GoRoute(
            path: '/admin/cursos',
            builder: (context, state) => const AcademyAdminPage(),
          ),
          GoRoute(
            path: '/admin/fornecedores',
            builder: (context, state) => const AdminSuppliersPage(),
          ),
          GoRoute(
            path: '/como-usar',
            builder: (context, state) => const ComoUsarPage(),
          ),
          GoRoute(
            path: '/termos',
            builder: (context, state) => const TermsPage(),
          ),
          GoRoute(
            path: '/politica-de-privacidade',
            builder: (context, state) => const PrivacyPage(),
          ),
          GoRoute(
            path: '/admin',
            builder: (context, state) => const AdminPage(),
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) =>
        _NotFoundPage(location: state.uri.toString()),
  );
  ref.onDispose(() {
    refresh.dispose();
    router.dispose();
  });
  return router;
});

class _NotFoundPage extends StatelessWidget {
  const _NotFoundPage({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: Colors.redAccent,
              ),
              const SizedBox(height: 16),
              const Text(
                'Página não encontrada',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(location, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/'),
                child: const Text('Ir para início'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
