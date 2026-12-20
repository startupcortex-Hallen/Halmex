import 'package:flutter_test/flutter_test.dart';

import 'package:halmex/core/models/negotiation_target.dart';
import 'package:halmex/core/models/product.dart';
import 'package:halmex/core/models/product_negotiation.dart';
import 'package:halmex/core/models/product_proposal.dart';
import 'package:halmex/core/repositories/demo_repository.dart';

void main() {
  group('ProductNegotiation', () {
    test('define os tipos de oferta permitidos por modo', () {
      expect(
        const ProductNegotiation(mode: NegotiationMode.cashOnly)
            .allowedOfferTypes,
        [ProposalOfferType.cash],
      );
      expect(
        const ProductNegotiation(mode: NegotiationMode.tradeOnly)
            .allowedOfferTypes,
        [ProposalOfferType.trade],
      );
      expect(
        const ProductNegotiation(mode: NegotiationMode.tradePlusCash)
            .allowedOfferTypes,
        [ProposalOfferType.tradePlusCash],
      );
      expect(
        const ProductNegotiation(mode: NegotiationMode.openToOffers)
            .allowedOfferTypes,
        containsAll([
          ProposalOfferType.cash,
          ProposalOfferType.trade,
          ProposalOfferType.tradePlusCash,
        ]),
      );
    });

    test('respeita categorias aceitas na troca', () {
      const negotiation = ProductNegotiation(
        mode: NegotiationMode.tradeOnly,
        acceptSameCategory: true,
        acceptOtherCategories: false,
        acceptedCategories: ['Android'],
      );
      expect(
        negotiation.allowsCategory('iPhone', targetCategory: 'iPhone'),
        isTrue,
      );
      expect(
        negotiation.allowsCategory('Android', targetCategory: 'iPhone'),
        isTrue,
      );
      expect(
        negotiation.allowsCategory('Notebook', targetCategory: 'iPhone'),
        isFalse,
      );
    });

    test('bloqueia categorias quando nenhuma regra permite', () {
      const negotiation = ProductNegotiation(
        mode: NegotiationMode.tradeOnly,
        acceptSameCategory: false,
        acceptOtherCategories: false,
        acceptedCategories: [],
      );
      expect(negotiation.hasAnyCategoryRule, isFalse);
      expect(
        negotiation.allowsCategory('iPhone', targetCategory: 'iPhone'),
        isFalse,
      );
    });
  });

  group('Product', () {
    test('serializa e recupera configuração de negociação', () {
      const product = Product(
        id: 'p1',
        storeId: 's1',
        name: 'iPhone 15',
        priceCents: 200000,
        negotiation: ProductNegotiation(
          mode: NegotiationMode.tradePlusCash,
          minCashCents: 50000,
          acceptSameCategory: true,
          acceptOtherCategories: false,
          acceptedCategories: ['iPhone'],
          acceptCustomProposals: true,
          notes: 'Aceito outro celular como parte do pagamento.',
        ),
      );
      final map = product.toMap();
      expect(map['negotiation_mode'], 'TRADE_PLUS_CASH');
      expect(map['trade_min_cash_cents'], 50000);
      expect(map['trade_accepted_categories'], ['iPhone']);
      final restored = Product.fromMap({...map, 'id': 'p1', 'store_id': 's1'});
      expect(restored.negotiation.mode, NegotiationMode.tradePlusCash);
      expect(restored.negotiation.minCashCents, 50000);
      expect(restored.negotiation.acceptOtherCategories, isFalse);
      expect(restored.negotiation.acceptedCategories, ['iPhone']);
      expect(restored.negotiation.acceptCustomProposals, isTrue);
      expect(
        restored.negotiation.notes,
        'Aceito outro celular como parte do pagamento.',
      );
    });

    test('mantém padrão somente dinheiro quando colunas não existem', () {
      final product = Product.fromMap({
        'id': 'p2',
        'store_id': 's1',
        'name': 'iPhone 11',
      });
      expect(product.negotiation.mode, NegotiationMode.cashOnly);
      expect(product.negotiation.minCashCents, 0);
    });
  });

  group('ProductProposal', () {
    test('calcula total ofertado e diferença da troca com torna', () {
      final proposal = ProductProposal.fromMap({
        'id': 'prop1',
        'store_id': 's1',
        'product_title': 'iPhone 15',
        'product_price_cents': 200000,
        'buyer_user_id': 'u2',
        'offer_type': 'TRADE_PLUS_CASH',
        'offered_product_source': 'EXTERNAL',
        'offered_product_name': 'iPhone 11',
        'offered_product_estimated_cents': 120000,
        'offered_product_image_urls': ['https://example.com/a.jpg'],
        'cash_cents': 80000,
        'status': 'PENDING',
      });
      expect(proposal.offeredTotalCents, 200000);
      expect(proposal.differenceCents, 0);
      expect(proposal.hasOfferedProduct, isTrue);
      expect(proposal.status, ProposalStatus.pending);
    });

    test('calcula diferença quando oferta fica abaixo do anunciado', () {
      final proposal = ProductProposal.fromMap({
        'id': 'prop2',
        'store_id': 's1',
        'product_price_cents': 215000,
        'buyer_user_id': 'u2',
        'offer_type': 'TRADE_PLUS_CASH',
        'offered_product_estimated_cents': 120000,
        'cash_cents': 80000,
      });
      expect(proposal.differenceCents, 15000);
    });

    test('oferta em dinheiro não inclui produto', () {
      final proposal = ProductProposal.fromMap({
        'id': 'prop3',
        'store_id': 's1',
        'product_price_cents': 200000,
        'buyer_user_id': 'u2',
        'offer_type': 'CASH',
        'cash_cents': 190000,
      });
      expect(proposal.offeredTotalCents, 190000);
      expect(proposal.hasOfferedProduct, isFalse);
      expect(proposal.differenceCents, 10000);
    });
  });

  group('NegotiationTarget', () {
    test('inclui imagem principal e negociação do mapa', () {
      final target = NegotiationTarget.fromMap({
        'product_id': 'p1',
        'store_id': 's1',
        'store_name': 'Loja',
        'title': 'iPhone 15',
        'price_cents': 200000,
        'image_url': 'https://example.com/main.jpg',
        'image_urls': ['https://example.com/1.jpg'],
        'negotiation_mode': 'OPEN_TO_OFFERS',
        'trade_accept_other_categories': false,
        'is_mine': false,
      });
      expect(target.primaryImageUrl, 'https://example.com/main.jpg');
      expect(target.imageUrls.length, 2);
      expect(target.negotiation.mode, NegotiationMode.openToOffers);
      expect(target.negotiation.acceptOtherCategories, isFalse);
    });
  });

  group('DemoRepository propostas', () {
    test('envia, recebe e responde propostas', () async {
      final repo = DemoRepository();
      await repo.acceptMarketplaceTerms();
      final feed = await repo.getMarketplaceFeed();
      final partnerListing =
          feed.where((listing) => listing.productId == 'partner-p1').first;
      expect(partnerListing.negotiation.mode, NegotiationMode.tradePlusCash);

      final target = await repo.getNegotiationTarget('partner-p1');
      expect(target, isNotNull);
      expect(target!.isMine, isFalse);
      expect(target.negotiation.minCashCents, 150000);

      final sent = await repo.submitProductProposal(
        const ProductProposalDraft(
          productId: 'partner-p1',
          offerType: ProposalOfferType.tradePlusCash,
          offeredSource: OfferedProductSource.halmex,
          offeredProductId: 'p4',
          offeredProductName: 'iPhone 13',
          offeredProductCategory: 'iPhone',
          offeredProductEstimatedCents: 215000,
          offeredProductImageUrls: ['https://example.com/iphone.jpg'],
          cashCents: 150000,
          message: 'Consigo fechar hoje.',
        ),
      );
      expect(sent.status, ProposalStatus.pending);
      expect(sent.buyerUserId, 'demo-user');

      final proposals = await repo.getProposals();
      expect(proposals.any((proposal) => proposal.id == sent.id), isTrue);

      final received = proposals.firstWhere(
        (proposal) => proposal.id == 'demo-proposal-received',
      );
      await repo.respondProductProposal(
        received.id,
        ProposalStatus.accepted,
        message: 'Fechado!',
      );
      final updated = await repo.getProposal(received.id);
      expect(updated!.status, ProposalStatus.accepted);
      expect(updated.responseMessage, 'Fechado!');

      await repo.cancelProductProposal(sent.id);
      final canceled = await repo.getProposal(sent.id);
      expect(canceled!.status, ProposalStatus.canceled);
    });

    test('valida duplicidade, torna mínima e categoria no modo demo', () async {
      final repo = DemoRepository();
      await repo.acceptMarketplaceTerms();
      await repo.submitProductProposal(
        const ProductProposalDraft(
          productId: 'partner-p1',
          offerType: ProposalOfferType.tradePlusCash,
          offeredSource: OfferedProductSource.external,
          offeredProductName: 'iPhone 11',
          offeredProductCategory: 'iPhone',
          offeredProductEstimatedCents: 150000,
          offeredProductImageUrls: ['https://example.com/a.jpg'],
          cashCents: 150000,
        ),
      );
      await expectLater(
        repo.submitProductProposal(
          const ProductProposalDraft(
            productId: 'partner-p1',
            offerType: ProposalOfferType.tradePlusCash,
            offeredSource: OfferedProductSource.external,
            offeredProductName: 'iPhone 11',
            offeredProductCategory: 'iPhone',
            offeredProductEstimatedCents: 150000,
            offeredProductImageUrls: ['https://example.com/a.jpg'],
            cashCents: 150000,
          ),
        ),
        throwsA(
          predicate((e) => e.toString().contains('pendente')),
        ),
      );
    });

    test('valida torna mínima antes de criar proposta', () async {
      final repo = DemoRepository();
      await repo.acceptMarketplaceTerms();
      await expectLater(
        repo.submitProductProposal(
          const ProductProposalDraft(
            productId: 'partner-p1',
            offerType: ProposalOfferType.tradePlusCash,
            offeredSource: OfferedProductSource.external,
            offeredProductName: 'iPhone 11',
            offeredProductCategory: 'iPhone',
            offeredProductEstimatedCents: 150000,
            offeredProductImageUrls: ['https://example.com/a.jpg'],
            cashCents: 10000,
          ),
        ),
        throwsA(predicate((e) => e.toString().contains('mínimo'))),
      );
    });

    test('vendedor cria contraproposta, thread mantém histórico e pode cancelar', () async {
      final repo = DemoRepository();
      final received = await repo.getProposal('demo-proposal-received');
      expect(received, isNotNull);
      expect(received!.canRespond('demo-user'), isTrue);
      expect(received.canCancel('demo-user'), isFalse);

      final counter = await repo.counterProductProposal(
        proposalId: received.id,
        draft: const ProductProposalDraft(
          productId: 'p4',
          offerType: ProposalOfferType.tradePlusCash,
          offeredSource: OfferedProductSource.external,
          offeredProductName: 'iPhone 12 64Gb',
          offeredProductCategory: 'iPhone',
          offeredProductEstimatedCents: 120000,
          cashCents: 100000,
          message: 'Aceito com mais 20 mil de torna.',
        ),
      );
      expect(counter.senderRole, ProposalSenderRole.seller);
      expect(counter.offerRound, 2);
      expect(counter.parentProposalId, received.id);
      expect(counter.effectiveThreadId, received.effectiveThreadId);
      expect(counter.status, ProposalStatus.pending);
      expect(counter.cashCents, 100000);

      final original = await repo.getProposal(received.id);
      expect(original!.status, ProposalStatus.countered);

      final thread = await repo.getProposalThread(received.id);
      expect(thread, isNotNull);
      expect(thread!.proposals.length, 2);
      expect(thread.root!.id, received.id);
      expect(thread.latest!.id, counter.id);
      expect(thread.pending!.id, counter.id);
      expect(
        thread.events.any((event) => event.eventType == ProposalEventType.created),
        isTrue,
      );
      expect(
        thread.events.any(
          (event) => event.eventType == ProposalEventType.countered,
        ),
        isTrue,
      );

      // Quem enviou a contraproposta (vendedor/demo) não pode respondê-la.
      expect(counter.canRespond('demo-user'), isFalse);
      expect(counter.canCancel('demo-user'), isTrue);
      await expectLater(
        repo.respondProductProposal(counter.id, ProposalStatus.accepted),
        throwsA(predicate((e) => e.toString().contains('destinatário'))),
      );

      await repo.cancelProductProposal(counter.id);
      final canceled = await repo.getProposal(counter.id);
      expect(canceled!.status, ProposalStatus.canceled);
      expect((await repo.getProposalThread(received.id))!.pending, isNull);
    });
  });

  group('Threads, contrapropostas e histórico (modelo)', () {
    ProductProposal buildProposal({
      required String id,
      required String threadId,
      required int round,
      required ProposalSenderRole senderRole,
      required ProposalStatus status,
      String buyerUserId = 'buyer-1',
      String? parentId,
    }) {
      return ProductProposal.fromMap({
        'id': id,
        'thread_id': threadId,
        'parent_proposal_id': parentId,
        'offer_round': round,
        'sender_role': senderRole.value,
        'store_id': 'store-1',
        'buyer_user_id': buyerUserId,
        'offer_type': 'CASH',
        'cash_cents': 10000,
        'status': status.value,
        'created_at': '2026-12-20T10:0$round:00Z',
      });
    }

    test('serializa thread, papel do remetente e rodada', () {
      final proposal = ProductProposal.fromMap({
        'id': 'p2',
        'thread_id': 'p1',
        'parent_proposal_id': 'p1',
        'offer_round': 2,
        'sender_role': 'SELLER',
        'store_id': 's1',
        'buyer_user_id': 'buyer-1',
        'offer_type': 'CASH',
        'cash_cents': 20000,
        'status': 'PENDING',
      });
      expect(proposal.effectiveThreadId, 'p1');
      expect(proposal.parentProposalId, 'p1');
      expect(proposal.offerRound, 2);
      expect(proposal.senderRole, ProposalSenderRole.seller);
      expect(proposal.isCounterProposal, isTrue);
      expect(proposal.status, ProposalStatus.pending);
    });

    test('quem pode responder e cancelar cada oferta', () {
      final buyerOffer = buildProposal(
        id: 'a',
        threadId: 't1',
        round: 1,
        senderRole: ProposalSenderRole.buyer,
        status: ProposalStatus.pending,
      );
      expect(buyerOffer.canRespond('buyer-1'), isFalse);
      expect(buyerOffer.canCancel('buyer-1'), isTrue);
      expect(buyerOffer.canRespond('seller-1'), isTrue);
      expect(buyerOffer.canCancel('seller-1'), isFalse);

      final sellerCounter = buildProposal(
        id: 'b',
        threadId: 't1',
        round: 2,
        senderRole: ProposalSenderRole.seller,
        status: ProposalStatus.pending,
        parentId: 'a',
      );
      expect(sellerCounter.canRespond('buyer-1'), isTrue);
      expect(sellerCounter.canCancel('buyer-1'), isFalse);
      expect(sellerCounter.canRespond('seller-1'), isFalse);
      expect(sellerCounter.canCancel('seller-1'), isTrue);
      expect(sellerCounter.canRespond(null), isFalse);
    });

    test('status COUNTERED é reconhecido e não é final nem pendente', () {
      expect(ProposalStatusX.fromValue('COUNTERED'), ProposalStatus.countered);
      expect(ProposalStatus.countered.isPending, isFalse);
      expect(ProposalStatus.countered.isFinal, isFalse);
      expect(ProposalStatus.accepted.isFinal, isTrue);
    });

    test('agrupa threads pela proposta mais recente', () {
      final older = buildProposal(
        id: 'p1',
        threadId: 't1',
        round: 1,
        senderRole: ProposalSenderRole.buyer,
        status: ProposalStatus.countered,
      );
      final counter = buildProposal(
        id: 'p2',
        threadId: 't1',
        round: 2,
        senderRole: ProposalSenderRole.seller,
        status: ProposalStatus.pending,
        parentId: 'p1',
      );
      final otherThread = buildProposal(
        id: 'p3',
        threadId: 't2',
        round: 1,
        senderRole: ProposalSenderRole.buyer,
        status: ProposalStatus.accepted,
      );
      final latest = latestProposalsByThread([older, counter, otherThread]);
      expect(latest.length, 2);
      expect(latest.any((item) => item.id == 'p2'), isTrue);
      expect(latest.any((item) => item.id == 'p3'), isTrue);
      expect(latest.any((item) => item.id == 'p1'), isFalse);
    });

    test('thread expõe última oferta e pendente', () {
      final root = buildProposal(
        id: 'p1',
        threadId: 't1',
        round: 1,
        senderRole: ProposalSenderRole.buyer,
        status: ProposalStatus.countered,
      );
      final counter = buildProposal(
        id: 'p2',
        threadId: 't1',
        round: 2,
        senderRole: ProposalSenderRole.seller,
        status: ProposalStatus.pending,
        parentId: 'p1',
      );
      final thread = ProposalThread(proposals: [root, counter]);
      expect(thread.root!.id, 'p1');
      expect(thread.latest!.id, 'p2');
      expect(thread.pending!.id, 'p2');

      final closed = ProposalThread(
        proposals: [
          root,
          buildProposal(
            id: 'p2',
            threadId: 't1',
            round: 2,
            senderRole: ProposalSenderRole.seller,
            status: ProposalStatus.rejected,
            parentId: 'p1',
          ),
        ],
      );
      expect(closed.pending, isNull);
    });

    test('evento de histórico é parseado com papel e tipo', () {
      final event = ProductProposalEvent.fromMap({
        'id': 'e1',
        'thread_id': 't1',
        'proposal_id': 'p1',
        'event_type': 'COUNTERED',
        'actor_role': 'SELLER',
        'actor_user_id': 'seller-1',
        'message': '',
        'created_at': '2026-12-20T12:00:00Z',
      });
      expect(event.eventType, ProposalEventType.countered);
      expect(event.actorRole, ProposalSenderRole.seller);
      expect(event.eventType.label, 'Contraproposta enviada');
      expect(
        ProductProposalEvent.fromMap({
          'id': 'e2',
          'thread_id': 't1',
          'event_type': 'ACCEPTED',
          'actor_role': 'SYSTEM',
        }).actorRole,
        isNull,
      );
    });
  });
}
