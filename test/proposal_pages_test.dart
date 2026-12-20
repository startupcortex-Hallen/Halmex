import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:halmex/core/models/app_user.dart';
import 'package:halmex/core/models/negotiation_target.dart';
import 'package:halmex/core/models/product.dart';
import 'package:halmex/core/models/product_negotiation.dart';
import 'package:halmex/core/models/product_proposal.dart';
import 'package:halmex/core/providers/app_providers.dart';
import 'package:halmex/core/providers/auth_controller.dart';
import 'package:halmex/core/theme/app_theme_spec.dart';
import 'package:halmex/features/negotiations/presentation/counter_proposal_page.dart';
import 'package:halmex/features/negotiations/presentation/proposal_detail_page.dart';
import 'package:halmex/features/negotiations/presentation/proposals_page.dart';

AppAuthState _demoAuth() => const AppAuthState(
  user: AppUser(
    id: 'demo-user',
    email: 'demo@halmex.app',
    name: 'MT Briques',
    role: 'owner',
  ),
);

ProductProposal _receivedProposal({
  String status = 'PENDING',
  String id = 'demo-proposal-received',
  int round = 1,
  String senderRole = 'BUYER',
  String? parentId,
  int cashCents = 80000,
}) {
  return ProductProposal.fromMap({
    'id': id,
    'thread_id': 'demo-proposal-received',
    'parent_proposal_id': parentId,
    'sender_role': senderRole,
    'offer_round': round,
    'store_id': 'demo-store',
    'product_id': 'p4',
    'product_title': 'iPhone 13 de 128Gb',
    'product_price_cents': 215000,
    'buyer_user_id': 'demo-buyer-1',
    'buyer_name': 'Carlos Menezes',
    'buyer_phone': '21988887777',
    'offer_type': 'TRADE_PLUS_CASH',
    'offered_product_source': 'EXTERNAL',
    'offered_product_name': 'iPhone 12 64Gb',
    'offered_product_category': 'iPhone',
    'offered_product_condition': 'Usado',
    'offered_product_estimated_cents': 120000,
    'cash_cents': cashCents,
    'message': 'Consigo fechar hoje.',
    'status': status,
    'created_at': '2026-12-20T10:00:00Z',
  });
}

ProductProposal _sentProposal() {
  return ProductProposal.fromMap({
    'id': 'sent-1',
    'thread_id': 'sent-1',
    'sender_role': 'BUYER',
    'offer_round': 1,
    'store_id': 'partner-store',
    'product_id': 'partner-p1',
    'product_title': 'iPhone 14 Pro 256Gb',
    'product_price_cents': 480000,
    'buyer_user_id': 'demo-user',
    'buyer_name': 'MT Briques',
    'offer_type': 'CASH',
    'cash_cents': 450000,
    'status': 'ACCEPTED',
    'created_at': '2026-12-19T10:00:00Z',
  });
}

NegotiationTarget _target() => const NegotiationTarget(
  productId: 'p4',
  storeId: 'demo-store',
  storeName: 'MT Briques',
  title: 'iPhone 13 de 128Gb',
  category: 'iPhone',
  priceCents: 215000,
  negotiation: ProductNegotiation(
    mode: NegotiationMode.tradePlusCash,
    minCashCents: 50000,
    acceptSameCategory: true,
    acceptOtherCategories: true,
    acceptCustomProposals: true,
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  Future<ProviderContainer> makeContainer({
    List<ProductProposal>? proposals,
    ProposalThread? thread,
    Map<String, NegotiationTarget?>? targets,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authStateProvider.overrideWithValue(_demoAuth()),
        proposalsProvider.overrideWith(
          (ref) async => proposals ?? [_receivedProposal(), _sentProposal()],
        ),
        proposalThreadProvider.overrideWith((ref, id) async {
          if (id == 'demo-proposal-received') {
            return thread ??
                ProposalThread(
                  proposals: [_receivedProposal()],
                  events: [
                    ProductProposalEvent.fromMap({
                      'id': 'e1',
                      'thread_id': 'demo-proposal-received',
                      'proposal_id': 'demo-proposal-received',
                      'event_type': 'CREATED',
                      'actor_role': 'BUYER',
                      'actor_user_id': 'demo-buyer-1',
                      'message': 'Consigo fechar hoje.',
                      'created_at': '2026-12-20T10:00:00Z',
                    }),
                  ],
                );
          }
          return null;
        }),
        negotiationTargetProvider.overrideWith((ref, productId) async {
          if (targets != null) return targets[productId];
          return productId == 'p4' ? _target() : null;
        }),
        productsProvider.overrideWith((ref) async => const <Product>[]),
      ],
    );
  }

  Widget appWith(ProviderContainer container, GoRouter router) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: router,
        theme: AppThemeCatalog.originalTheme.theme(Brightness.dark),
      ),
    );
  }

  testWidgets('ProposalsPage mostra recebidas/enviadas e filtro por status', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = await makeContainer();
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: '/propostas',
      routes: [
        GoRoute(
          path: '/propostas',
          builder: (context, state) => const ProposalsPage(),
        ),
        GoRoute(
          path: '/propostas/:id',
          builder: (context, state) => const Scaffold(body: Text('DETALHE')),
        ),
        GoRoute(
          path: '/repasses',
          builder: (context, state) => const Scaffold(body: Text('MARKET')),
        ),
        GoRoute(
          path: '/produtos',
          builder: (context, state) => const Scaffold(body: Text('PRODUTOS')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(appWith(container, router));
    await tester.pumpAndSettle();

    expect(find.text('Negociações que outros lojistas iniciaram com seus produtos.'), findsOneWidget);
    expect(find.text('iPhone 13 de 128Gb'), findsOneWidget);
    expect(find.text('Aguardando sua resposta'), findsOneWidget);
    expect(find.text('iPhone 14 Pro 256Gb'), findsNothing);

    // Alterna para enviadas.
    await tester.tap(find.text('Enviadas'));
    await tester.pumpAndSettle();
    expect(find.text('iPhone 14 Pro 256Gb'), findsOneWidget);
    expect(find.text('iPhone 13 de 128Gb'), findsNothing);

    // Filtra por aceitas: a thread enviada está aceita.
    await tester.tap(find.text('Aceitas'));
    await tester.pumpAndSettle();
    expect(find.text('iPhone 14 Pro 256Gb'), findsOneWidget);

    // Filtra por recusadas: nenhuma.
    await tester.tap(find.text('Recusadas'));
    await tester.pumpAndSettle();
    expect(find.text('Nenhuma proposta com este status'), findsOneWidget);
  });

  testWidgets('ProposalDetailPage exibe rodadas, histórico e ações', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final initial = _receivedProposal();
    final counter = _receivedProposal(
      id: 'counter-1',
      round: 2,
      senderRole: 'SELLER',
      parentId: initial.id,
      cashCents: 100000,
      status: 'PENDING',
    );
    final thread = ProposalThread(
      proposals: [initial.copyWith(status: ProposalStatus.countered), counter],
      events: [
        ProductProposalEvent.fromMap({
          'id': 'e1',
          'thread_id': 'demo-proposal-received',
          'proposal_id': initial.id,
          'event_type': 'CREATED',
          'actor_role': 'BUYER',
          'actor_user_id': 'demo-buyer-1',
          'created_at': '2026-12-20T10:00:00Z',
        }),
        ProductProposalEvent.fromMap({
          'id': 'e2',
          'thread_id': 'demo-proposal-received',
          'proposal_id': initial.id,
          'event_type': 'COUNTERED',
          'actor_role': 'SELLER',
          'actor_user_id': 'demo-user',
          'created_at': '2026-12-20T10:05:00Z',
        }),
      ],
    );
    final container = await makeContainer(thread: thread);
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: '/propostas/demo-proposal-received',
      routes: [
        GoRoute(
          path: '/propostas/:id',
          builder: (context, state) => Scaffold(
            body: ProposalDetailPage(proposalId: state.pathParameters['id']!),
          ),
        ),
        GoRoute(
          path: '/propostas/:id/contraproposta',
          builder: (context, state) => Scaffold(
            body: CounterProposalPage(proposalId: state.pathParameters['id']!),
          ),
        ),
        GoRoute(
          path: '/propostas',
          builder: (context, state) => const Scaffold(body: Text('LISTA')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(appWith(container, router));
    await tester.pumpAndSettle();

    expect(find.text('Negociação recebida'), findsOneWidget);
    expect(find.text('Proposta inicial'), findsOneWidget);
    expect(find.text('Contraproposta #2'), findsWidgets);
    expect(find.text('HISTÓRICO'), findsOneWidget);
    expect(find.text('Proposta enviada'), findsOneWidget);
    expect(find.text('Contraproposta enviada'), findsWidgets);
    // Contraproposta pendente foi enviada pelo vendedor (demo-user):
    // comprador (demo-buyer-1) é quem deve responder, não o demo-user.
    expect(find.text('Aceitar proposta'), findsNothing);
    expect(find.text('Cancelar contraproposta'), findsOneWidget);
  });

  testWidgets('ProposalDetailPage permite abrir o formulário de contraproposta', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = await makeContainer();
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: '/propostas/demo-proposal-received',
      routes: [
        GoRoute(
          path: '/propostas/:id',
          builder: (context, state) => Scaffold(
            body: ProposalDetailPage(proposalId: state.pathParameters['id']!),
          ),
        ),
        GoRoute(
          path: '/propostas/:id/contraproposta',
          builder: (context, state) => Scaffold(
            body: CounterProposalPage(proposalId: state.pathParameters['id']!),
          ),
        ),
        GoRoute(
          path: '/propostas',
          builder: (context, state) => const Scaffold(body: Text('LISTA')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(appWith(container, router));
    await tester.pumpAndSettle();

    expect(find.text('Aceitar proposta'), findsOneWidget);
    expect(find.text('Fazer contraproposta'), findsOneWidget);

    await tester.tap(find.text('Fazer contraproposta'));
    await tester.pumpAndSettle();
    expect(find.text('Enviar contraproposta'), findsOneWidget);
  });

  testWidgets('CounterProposalPage valida torna e envia contraproposta', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = await makeContainer();
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: '/propostas/demo-proposal-received/contraproposta',
      routes: [
        GoRoute(
          path: '/propostas/:id/contraproposta',
          builder: (context, state) => Scaffold(
            body: CounterProposalPage(proposalId: state.pathParameters['id']!),
          ),
        ),
        GoRoute(
          path: '/propostas/:id',
          builder: (context, state) => Scaffold(
            body: ProposalDetailPage(proposalId: state.pathParameters['id']!),
          ),
        ),
        GoRoute(
          path: '/propostas',
          builder: (context, state) => const Scaffold(body: Text('LISTA')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(appWith(container, router));
    await tester.pumpAndSettle();

    expect(find.text('Fazer contraproposta'), findsOneWidget);
    expect(find.text('Enviar contraproposta'), findsOneWidget);
    expect(find.text('iPhone 13 de 128Gb'), findsWidgets);

    // Campos de texto visíveis (sem contar dropdown): nome, categoria,
    // estimado, descrição, dinheiro, mensagem.
    final textFields = find.byType(TextFormField);
    expect(textFields, findsNWidgets(6));

    // Limpa o valor em dinheiro e tenta enviar -> validação.
    await tester.enterText(textFields.at(4), '');
    await tester.pump();
    await tester.ensureVisible(find.text('Enviar contraproposta'));
    await tester.tap(find.text('Enviar contraproposta'));
    await tester.pumpAndSettle();
    expect(find.text('Informe o valor em dinheiro.'), findsOneWidget);

    // Preenche torna acima do mínimo e envia.
    await tester.enterText(textFields.at(4), '1.000,00');
    await tester.pump();
    await tester.ensureVisible(find.text('Enviar contraproposta'));
    await tester.tap(find.text('Enviar contraproposta'));
    await tester.pumpAndSettle();

    final proposals = await container.read(repositoryProvider).getProposals();
    final counter = proposals.where(
      (proposal) => proposal.senderRole == ProposalSenderRole.seller && proposal.offerRound == 2,
    );
    expect(counter.length, 1);
    expect(counter.first.cashCents, 100000);
    expect(counter.first.productId, 'p4');
    expect(counter.first.parentProposalId, 'demo-proposal-received');
  });
}
