import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:uuid/uuid.dart';

import '../data/demo_data.dart';
import '../models/ad_generation.dart';
import '../models/assistant_message.dart';
import '../models/dashboard_stats.dart';
import '../models/fiado.dart';
import '../models/imei_validation.dart';
import '../models/marketplace_listing.dart';
import '../models/negotiation_target.dart';
import '../models/notification_item.dart';
import '../models/plan.dart';
import '../models/product.dart';
import '../models/product_negotiation.dart';
import '../models/product_proposal.dart';
import '../models/radar.dart';
import '../models/sale.dart';
import '../models/service_order.dart';
import '../models/store.dart';
import '../models/store_photo.dart';
import '../models/vip_supplier.dart';
import '../models/warranty.dart';
import 'app_repository.dart';

class DemoRepository implements AppRepository {
  DemoRepository() {
    _products = List.of(DemoData.products);
    _sales = List.of(DemoData.sales);
    _fiados = List.of(DemoData.fiados);
    _serviceOrders = List.of(DemoData.serviceOrders);
    _warranties = List.of(DemoData.warranties);
    _searches = List.of(DemoData.searches);
    _opportunities = List.of(DemoData.opportunities);
    _notifications = List.of(DemoData.notifications);
    _assistantMessages = List.of(DemoData.assistantMessages);
    _proposals = [
      ProductProposal(
        id: 'demo-proposal-received',
        storeId: DemoData.storeId,
        productId: 'p4',
        productTitle: 'iPhone 13 de 128Gb',
        productPriceCents: 215000,
        productImageUrl: _products
            .where((product) => product.id == 'p4')
            .firstOrNull
            ?.imageUrl,
        buyerUserId: 'demo-buyer-1',
        buyerName: 'Carlos Menezes',
        buyerPhone: '21988887777',
        buyerEmail: 'carlos@menezescelulares.com',
        buyerStoreId: 'demo-store-3',
        buyerStoreName: 'Menezes Celulares',
        offerType: ProposalOfferType.tradePlusCash,
        offeredSource: OfferedProductSource.external,
        offeredProductName: 'iPhone 12 64Gb',
        offeredProductDescription: 'Aparelho usado, bateria em 89%, com caixa.',
        offeredProductCategory: 'iPhone',
        offeredProductCondition: 'Usado',
        offeredProductEstimatedCents: 120000,
        offeredProductImageUrls: const [
          'https://images.unsplash.com/photo-1632661674596-df8be070a5c5?w=500&q=80',
        ],
        cashCents: 80000,
        message: 'Consigo fechar hoje e levar na hora.',
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
    ];
  }

  late List<ProductProposal> _proposals;

  static const _partnerProduct = Product(
    id: 'partner-p1',
    storeId: 'demo-store-2',
    name: 'iPhone 14 Pro 256Gb',
    description: 'Aparelho revisado, bateria 92%, com caixa e nota.',
    category: 'iPhone',
    condition: 'Usado',
    costCents: 360000,
    priceCents: 480000,
    stockQuantity: 1,
    status: ProductStatus.available,
    brand: 'Apple',
    model: 'iPhone 14 Pro',
    storage: '256 GB',
    imageUrl:
        'https://images.unsplash.com/photo-1695048133142-1a20484d2569?w=500&q=80',
    negotiation: ProductNegotiation(
      mode: NegotiationMode.tradePlusCash,
      minCashCents: 150000,
      acceptSameCategory: true,
      acceptOtherCategories: false,
      acceptedCategories: ['iPhone'],
      acceptCustomProposals: true,
      notes: 'Aceito iPhone 13 ou 14 como parte do pagamento.',
    ),
  );

  static const _uuid = Uuid();

  late List<Product> _products;
  late List<Sale> _sales;
  late List<Fiado> _fiados;
  late List<ServiceOrder> _serviceOrders;
  late List<Warranty> _warranties;
  late List<RadarSearch> _searches;
  late List<Opportunity> _opportunities;
  late List<NotificationItem> _notifications;
  late List<AssistantMessage> _assistantMessages;
  final List<Map<String, dynamic>> _imeiHistory = [];
  final Map<String, int> _businessGoals = {};
  final Set<String> _publishedProductIds = {};
  final List<AdGeneration> _adGenerations = [];
  final List<StorePhoto> _storePhotos = [];
  bool _marketplaceAccepted = false;
  Store _store = DemoData.store;

  @override
  Future<Store> getStore() async => _store;

  @override
  Future<Store> updateStore(Store store) async {
    _store = store;
    return _store;
  }

  @override
  Future<Store> getPublicStore(String slug) async => _store;

  @override
  Future<List<Product>> getPublicProducts(String slug) async {
    return _products.where((e) => e.status == ProductStatus.available).toList();
  }

  @override
  Future<List<StorePhoto>> getStorePhotos(String storeId) async =>
      List.unmodifiable(_storePhotos);

  @override
  Future<void> addStorePhoto(
    String storeId, {
    required String url,
    String? storagePath,
  }) async {
    _storePhotos.add(
      StorePhoto(
        id: 'demo-photo-${DateTime.now().microsecondsSinceEpoch}',
        storeId: storeId,
        url: url,
        storagePath: storagePath,
        sortOrder: _storePhotos.length,
      ),
    );
  }

  @override
  Future<void> deleteStorePhoto(String id) async {
    _storePhotos.removeWhere((photo) => photo.id == id);
  }

  @override
  Future<List<Product>> getProducts() async => List.unmodifiable(_products);

  @override
  Future<Product?> getProduct(String id) async {
    return _products.where((e) => e.id == id).firstOrNull;
  }

  @override
  Future<Product> saveProduct(Product product) async {
    final saved = product.id.isEmpty
        ? product.copyWith(id: _uuid.v4(), storeId: DemoData.storeId)
        : product;
    final index = _products.indexWhere((e) => e.id == saved.id);
    if (index == -1) {
      _products = [saved, ..._products];
    } else {
      _products[index] = saved;
    }
    return saved;
  }

  @override
  Future<void> deleteProduct(String id) async {
    _products = _products.where((e) => e.id != id).toList();
  }

  @override
  Future<String> uploadProductImage({
    required String productId,
    required Uint8List bytes,
    required String extension,
  }) async {
    return 'data:image/$extension;base64,${base64Encode(bytes)}';
  }

  @override
  Future<String> uploadStoreAsset({
    required String storeId,
    required Uint8List bytes,
    required String filename,
  }) async {
    return 'data:image/${filename.split('.').last};base64,${base64Encode(bytes)}';
  }

  @override
  Future<List<Sale>> getSales({DateTime? from, DateTime? to}) async {
    return _sales.where((sale) {
      if (from != null && sale.soldAt.isBefore(from)) return false;
      if (to != null && sale.soldAt.isAfter(to)) return false;
      return true;
    }).toList()..sort((a, b) => b.soldAt.compareTo(a.soldAt));
  }

  @override
  Future<Sale> saveSale(Sale sale) async {
    final saved = sale.id.isEmpty
        ? sale.copyWith(id: _uuid.v4(), storeId: DemoData.storeId)
        : sale;
    _sales = [saved, ..._sales.where((e) => e.id != saved.id)];
    for (final item in saved.items) {
      final index = _products.indexWhere((e) => e.id == item.productId);
      if (index != -1) {
        final product = _products[index];
        final remaining = (product.stockQuantity - item.quantity).clamp(
          0,
          999999,
        );
        _products[index] = product.copyWith(
          stockQuantity: remaining,
          status: remaining == 0 ? ProductStatus.sold : product.status,
        );
      }
    }
    if (saved.paymentType == SalePaymentType.fiado) {
      final existing = _fiados.where((e) => e.saleId == saved.id).firstOrNull;
      if (existing == null) {
        final installments = <FiadoInstallment>[];
        final count = saved.installments.clamp(1, 36);
        final base = saved.totalCents ~/ count;
        for (var i = 1; i <= count; i++) {
          installments.add(
            FiadoInstallment(
              id: _uuid.v4(),
              number: i,
              dueDate: DateTime.now().add(Duration(days: 30 * i)),
              amountCents: i == count
                  ? saved.totalCents - base * (count - 1)
                  : base,
            ),
          );
        }
        _fiados = [
          Fiado(
            id: _uuid.v4(),
            storeId: DemoData.storeId,
            customerId: saved.customerId,
            customerName: saved.customerName,
            customerPhone: saved.customerPhone,
            totalCents: saved.totalCents,
            paidCents: 0,
            status: FiadoStatus.open,
            createdAt: DateTime.now(),
            installments: installments,
            description: saved.items.map((e) => e.productName).join(', '),
            saleId: saved.id,
          ),
          ..._fiados,
        ];
      }
    }
    return saved;
  }

  @override
  Future<List<Fiado>> getFiados({DateTime? from, DateTime? to}) async {
    return _fiados.where((fiado) {
      if (from != null && fiado.createdAt.isBefore(from)) return false;
      if (to != null && fiado.createdAt.isAfter(to)) return false;
      return true;
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<Fiado> saveFiado(Fiado fiado) async {
    final saved = fiado.id.isEmpty
        ? fiado.copyWith(id: _uuid.v4(), storeId: DemoData.storeId)
        : fiado;
    _fiados = [saved, ..._fiados.where((e) => e.id != saved.id)];
    return saved;
  }

  @override
  Future<void> registerFiadoPayment(
    String fiadoId,
    int amountCents, {
    DateTime? paidAt,
  }) async {
    final index = _fiados.indexWhere((e) => e.id == fiadoId);
    if (index == -1) return;
    final current = _fiados[index];
    final paid = (current.paidCents + amountCents).clamp(0, current.totalCents);
    var remainingPayment = amountCents;
    final installments = current.installments.map((installment) {
      if (remainingPayment <= 0 || installment.isPaid) return installment;
      final toPay = min(remainingPayment, installment.remainingCents);
      remainingPayment -= toPay;
      return FiadoInstallment(
        id: installment.id,
        number: installment.number,
        dueDate: installment.dueDate,
        amountCents: installment.amountCents,
        paidCents: installment.paidCents + toPay,
        paidAt: paidAt ?? DateTime.now(),
      );
    }).toList();
    _fiados[index] = current.copyWith(
      paidCents: paid,
      status: paid >= current.totalCents
          ? FiadoStatus.paid
          : FiadoStatus.partial,
      installments: installments,
    );
  }

  @override
  Future<List<ServiceOrder>> getServiceOrders() async =>
      List.unmodifiable(_serviceOrders);

  @override
  Future<ServiceOrder> saveServiceOrder(ServiceOrder order) async {
    final saved = order.id.isEmpty
        ? order.copyWith(id: _uuid.v4(), storeId: DemoData.storeId)
        : order;
    _serviceOrders = [saved, ..._serviceOrders.where((e) => e.id != saved.id)];
    return saved;
  }

  @override
  Future<void> updateServiceOrderStatus(
    String id,
    ServiceOrderStatus status,
  ) async {
    final index = _serviceOrders.indexWhere((e) => e.id == id);
    if (index == -1) return;
    _serviceOrders[index] = _serviceOrders[index].copyWith(
      status: status,
      deliveredAt: status == ServiceOrderStatus.delivered
          ? DateTime.now()
          : null,
    );
  }

  @override
  Future<List<Warranty>> getWarranties() async =>
      List.unmodifiable(_warranties);

  @override
  Future<Warranty> saveWarranty(Warranty warranty) async {
    _warranties = [warranty, ..._warranties.where((e) => e.id != warranty.id)];
    return warranty;
  }

  @override
  Future<String> uploadDocumentPdf({
    required Uint8List bytes,
    required String filename,
  }) async {
    return 'demo-documents/$filename.pdf';
  }

  @override
  Future<void> saveDocumentRecord({
    required String type,
    String? referenceType,
    String? referenceId,
    required String number,
    required Map<String, dynamic> metadata,
    String? storagePath,
  }) async {}

  @override
  Future<List<RadarSearch>> getSearches() async => List.unmodifiable(_searches);

  @override
  Future<List<Map<String, dynamic>>> runSearch({
    required String storeId,
    String? searchId,
  }) async {
    throw StateError('O Radar real exige Supabase configurado.');
  }

  @override
  Future<RadarSearch> saveSearch(RadarSearch search) async {
    final saved = search.id.isEmpty
        ? search.copyWith(id: _uuid.v4(), storeId: DemoData.storeId)
        : search;
    _searches = [saved, ..._searches.where((e) => e.id != saved.id)];
    return saved;
  }

  @override
  Future<void> toggleSearch(String id, bool active) async {
    final index = _searches.indexWhere((e) => e.id == id);
    if (index == -1) return;
    _searches[index] = _searches[index].copyWith(active: active);
  }

  @override
  Future<void> deleteSearch(String id) async {
    _searches = _searches.where((e) => e.id != id).toList();
    _opportunities = _opportunities.where((e) => e.searchId != id).toList();
  }

  @override
  Future<List<Opportunity>> getOpportunities({String? searchId}) async {
    final list =
        _opportunities
            .where((e) => searchId == null || e.searchId == searchId)
            .toList()
          ..sort((a, b) => b.foundAt.compareTo(a.foundAt));
    return list;
  }

  @override
  Future<void> updateOpportunityStatus(
    String id,
    OpportunityStatus status,
  ) async {
    final index = _opportunities.indexWhere((e) => e.id == id);
    if (index == -1) return;
    _opportunities[index] = _opportunities[index].copyWith(status: status);
  }

  @override
  Future<bool> hasMarketplaceTerms() async => _marketplaceAccepted;

  @override
  Future<void> acceptMarketplaceTerms() async {
    _marketplaceAccepted = true;
  }

  @override
  Future<List<MarketplaceListing>> getMarketplaceFeed() async {
    if (!_marketplaceAccepted) return const [];
    return [
      MarketplaceListing(
        id: 'demo-listing-${_partnerProduct.id}',
        productId: _partnerProduct.id,
        title: _partnerProduct.name,
        description: _partnerProduct.description,
        priceCents: _partnerProduct.priceCents,
        condition: _partnerProduct.condition,
        imageUrl: _partnerProduct.imageUrl,
        imageUrls: _partnerProduct.imageUrls,
        storeId: _partnerProduct.storeId,
        storeName: 'Loja Parceira',
        storeSlug: 'loja-parceira',
        city: 'São Paulo',
        state: 'SP',
        whatsapp: '5511988887777',
        publishedAt: DateTime.now(),
        isMine: false,
        negotiation: _partnerProduct.negotiation,
      ),
      ..._products
          .where((product) => product.status == ProductStatus.available)
          .map(
            (product) => MarketplaceListing(
              id: 'demo-listing-${product.id}',
              productId: product.id,
              title: product.name,
              description: product.description,
              priceCents: product.priceCents,
              condition: product.condition,
              imageUrl: product.imageUrl,
              imageUrls: product.imageUrls,
              storeId: _store.id,
              storeName: _store.name,
              storeSlug: _store.slug,
              city: _store.city,
              state: _store.state,
              whatsapp: _store.whatsapp,
              publishedAt: DateTime.now(),
              isMine: true,
              negotiation: product.negotiation,
            ),
          ),
    ];
  }

  @override
  Future<void> publishMarketplaceListing({
    required String productId,
    required int priceCents,
    String description = '',
  }) async {
    if (!_marketplaceAccepted) {
      throw StateError('Aceite os termos do marketplace.');
    }
    _publishedProductIds.add(productId);
  }

  @override
  Future<void> unpublishMarketplaceListing(String listingId) async {
    final productId = listingId.replaceFirst('demo-listing-', '');
    _publishedProductIds.remove(productId);
  }

  @override
  Future<NegotiationTarget?> getNegotiationTarget(String productId) async {
    if (productId.trim().isEmpty) return null;
    final own = _products
        .where((product) => product.id == productId)
        .firstOrNull;
    if (own != null) {
      if (own.status != ProductStatus.available) return null;
      return NegotiationTarget(
        productId: own.id,
        storeId: _store.id,
        storeName: _store.name,
        storeSlug: _store.slug,
        storeWhatsapp: _store.whatsapp,
        city: _store.city,
        state: _store.state,
        title: own.name,
        description: own.description,
        category: own.category,
        priceCents: own.priceCents,
        condition: own.condition,
        imageUrls: own.imageUrls.isEmpty
            ? [if (own.imageUrl?.trim().isNotEmpty ?? false) own.imageUrl!]
            : own.imageUrls,
        brand: own.brand,
        model: own.model,
        storage: own.storage,
        ram: own.ram,
        batteryHealth: own.batteryHealth,
        dualSim: own.dualSim,
        negotiation: own.negotiation,
        isMine: true,
      );
    }
    if (_partnerProduct.id == productId) {
      return NegotiationTarget(
        productId: _partnerProduct.id,
        storeId: _partnerProduct.storeId,
        storeName: 'Loja Parceira',
        storeSlug: 'loja-parceira',
        storeWhatsapp: '5511988887777',
        city: 'São Paulo',
        state: 'SP',
        title: _partnerProduct.name,
        description: _partnerProduct.description,
        category: 'iPhone',
        priceCents: 480000,
        condition: 'Usado',
        imageUrls: [
          'https://images.unsplash.com/photo-1695048133142-1a20484d2569?w=500&q=80',
        ],
        brand: 'Apple',
        model: 'iPhone 14 Pro',
        storage: '256 GB',
        negotiation: const ProductNegotiation(
          mode: NegotiationMode.tradePlusCash,
          minCashCents: 150000,
          acceptSameCategory: true,
          acceptOtherCategories: false,
          acceptedCategories: ['iPhone'],
          acceptCustomProposals: true,
          notes: 'Aceito iPhone 13 ou 14 como parte do pagamento.',
        ),
        isMine: false,
      );
    }
    return null;
  }

  @override
  Future<List<ProductProposal>> getProposals() async {
    final list = List.of(_proposals)
      ..sort(
        (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
          a.createdAt ?? DateTime.now(),
        ),
      );
    return list;
  }

  @override
  Future<ProductProposal?> getProposal(String id) async {
    return _proposals.where((proposal) => proposal.id == id).firstOrNull;
  }

  List<ProductProposalEvent> _eventsForThread(
    List<ProductProposal> threadProposals,
  ) {
    final events = <ProductProposalEvent>[];
    for (final proposal in threadProposals) {
      events.add(
        ProductProposalEvent(
          id: '${proposal.id}-created',
          threadId: proposal.effectiveThreadId,
          proposalId: proposal.id,
          eventType: ProposalEventType.created,
          actorRole: proposal.senderRole,
          actorUserId: proposal.senderRole == ProposalSenderRole.buyer
              ? proposal.buyerUserId
              : null,
          message: proposal.message,
          createdAt: proposal.createdAt,
        ),
      );
      final status = proposal.status;
      if (status == ProposalStatus.countered) {
        events.add(
          ProductProposalEvent(
            id: '${proposal.id}-countered',
            threadId: proposal.effectiveThreadId,
            proposalId: proposal.id,
            eventType: ProposalEventType.countered,
            actorRole: proposal.senderRole == ProposalSenderRole.buyer
                ? ProposalSenderRole.seller
                : ProposalSenderRole.buyer,
            createdAt: proposal.respondedAt ?? proposal.updatedAt,
          ),
        );
      } else if (status == ProposalStatus.accepted ||
          status == ProposalStatus.rejected ||
          status == ProposalStatus.canceled) {
        events.add(
          ProductProposalEvent(
            id: '${proposal.id}-${status.value}',
            threadId: proposal.effectiveThreadId,
            proposalId: proposal.id,
            eventType: switch (status) {
              ProposalStatus.accepted => ProposalEventType.accepted,
              ProposalStatus.rejected => ProposalEventType.rejected,
              _ => ProposalEventType.canceled,
            },
            actorRole: status == ProposalStatus.canceled
                ? proposal.senderRole
                : proposal.senderRole == ProposalSenderRole.buyer
                ? ProposalSenderRole.seller
                : ProposalSenderRole.buyer,
            message: proposal.responseMessage,
            createdAt: proposal.respondedAt ?? proposal.updatedAt,
          ),
        );
      }
    }
    events.sort((a, b) {
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aDate.compareTo(bDate);
    });
    return events;
  }

  @override
  Future<ProposalThread?> getProposalThread(String proposalId) async {
    final seed = await getProposal(proposalId);
    if (seed == null) return null;
    final threadId = seed.effectiveThreadId;
    final proposals = _proposals
        .where((proposal) => proposal.effectiveThreadId == threadId)
        .toList()
      ..sort((a, b) {
        if (a.offerRound != b.offerRound) {
          return a.offerRound.compareTo(b.offerRound);
        }
        final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return aDate.compareTo(bDate);
      });
    if (proposals.isEmpty) return null;
    return ProposalThread(
      proposals: proposals,
      events: _eventsForThread(proposals),
    );
  }

  void _validateDemoOffer(
    NegotiationTarget target,
    ProductProposalDraft draft, {
    bool requireImages = true,
  }) {
    if (!target.negotiation.allowsOffer(draft.offerType)) {
      throw StateError('Este anúncio não aceita esse tipo de proposta.');
    }
    if (draft.offerType.includesProduct) {
      if (draft.offeredProductName.trim().isEmpty) {
        throw StateError('Informe o nome do produto oferecido.');
      }
      if (requireImages &&
          draft.offeredSource == OfferedProductSource.external &&
          draft.offeredProductImageUrls.isEmpty) {
        throw StateError('Adicione ao menos uma foto do produto oferecido.');
      }
      if (!target.negotiation.allowsCategory(
        draft.offeredProductCategory,
        targetCategory: target.category,
      )) {
        throw StateError('O vendedor não aceita produtos dessa categoria.');
      }
    }
    if (draft.offerType.includesCash) {
      if (draft.cashCents <= 0) {
        throw StateError('Informe o valor em dinheiro.');
      }
      if (target.negotiation.minCashCents > 0 &&
          draft.cashCents < target.negotiation.minCashCents) {
        throw StateError(
          'O valor em dinheiro está abaixo do mínimo aceito pelo vendedor.',
        );
      }
    }
    if (draft.offeredProductId == target.productId) {
      throw StateError(
        'O produto oferecido deve ser diferente do produto anunciado.',
      );
    }
  }

  @override
  Future<T> withoutOfflineQueue<T>(Future<T> Function() action) => action();

  @override
  Future<ProductProposal> submitProductProposal(
    ProductProposalDraft draft,
  ) async {
    final target = await getNegotiationTarget(draft.productId);
    if (target == null) throw StateError('Produto não encontrado.');
    if (target.isMine) {
      throw StateError(
        'Você não pode enviar proposta para seu próprio produto.',
      );
    }
    final duplicate = _proposals.any(
      (proposal) =>
          proposal.productId == target.productId &&
          proposal.buyerUserId == DemoData.userId &&
          proposal.status.isPending,
    );
    if (duplicate) {
      throw StateError(
        'Você já tem uma proposta pendente para este produto.',
      );
    }
    _validateDemoOffer(target, draft);
    final images = draft.offerType.includesProduct
        ? draft.offeredProductImageUrls
        : const <String>[];
    final now = DateTime.now();
    final id = _uuid.v4();
    final proposal = ProductProposal(
      id: id,
      threadId: id,
      senderRole: ProposalSenderRole.buyer,
      offerRound: 1,
      storeId: target.storeId,
      productId: target.productId,
      productTitle: target.title,
      productPriceCents: target.priceCents,
      productImageUrl: target.primaryImageUrl,
      buyerUserId: DemoData.userId,
      buyerName: _store.ownerName.isEmpty ? _store.name : _store.ownerName,
      buyerPhone: _store.whatsapp,
      buyerEmail: 'demo@halmex.app',
      buyerStoreId: DemoData.storeId,
      buyerStoreName: _store.name,
      offerType: draft.offerType,
      offeredSource: draft.offerType.includesProduct
          ? draft.offeredSource
          : null,
      offeredProductId: draft.offerType.includesProduct
          ? draft.offeredProductId
          : null,
      offeredProductName: draft.offerType.includesProduct
          ? draft.offeredProductName
          : '',
      offeredProductDescription: draft.offerType.includesProduct
          ? draft.offeredProductDescription
          : '',
      offeredProductCategory: draft.offerType.includesProduct
          ? draft.offeredProductCategory
          : null,
      offeredProductCondition: draft.offerType.includesProduct
          ? draft.offeredProductCondition
          : null,
      offeredProductEstimatedCents: draft.offerType.includesProduct
          ? draft.offeredProductEstimatedCents
          : 0,
      offeredProductImageUrls: images,
      cashCents: draft.offerType.includesCash ? draft.cashCents : 0,
      message: draft.message,
      createdAt: now,
      updatedAt: now,
    );
    _proposals = [proposal, ..._proposals];
    return proposal;
  }

  @override
  Future<ProductProposal> counterProductProposal({
    required String proposalId,
    required ProductProposalDraft draft,
  }) async {
    final index = _proposals.indexWhere(
      (proposal) => proposal.id == proposalId,
    );
    if (index == -1) throw StateError('Proposta não encontrada.');
    final current = _proposals[index];
    if (!current.status.isPending) {
      throw StateError('Esta proposta já foi respondida.');
    }
    if (!current.canRespond(DemoData.userId)) {
      throw StateError('Você não pode responder esta proposta.');
    }
    final target = await getNegotiationTarget(current.productId ?? '');
    if (target == null) {
      throw StateError('Este produto não está mais disponível para negociação.');
    }
    final answeringAsSeller =
        current.senderRole == ProposalSenderRole.buyer;
    _validateDemoOffer(target, draft, requireImages: !answeringAsSeller);
    final now = DateTime.now();
    final id = _uuid.v4();
    final counter = ProductProposal(
      id: id,
      threadId: current.effectiveThreadId,
      parentProposalId: current.id,
      senderRole: answeringAsSeller
          ? ProposalSenderRole.seller
          : ProposalSenderRole.buyer,
      offerRound: current.offerRound + 1,
      storeId: current.storeId,
      productId: current.productId,
      productTitle: target.title,
      productPriceCents: target.priceCents,
      productImageUrl: target.primaryImageUrl,
      buyerUserId: current.buyerUserId,
      buyerName: current.buyerName,
      buyerPhone: current.buyerPhone,
      buyerEmail: current.buyerEmail,
      buyerStoreId: current.buyerStoreId,
      buyerStoreName: current.buyerStoreName,
      offerType: draft.offerType,
      offeredSource: draft.offerType.includesProduct
          ? (answeringAsSeller
                ? OfferedProductSource.external
                : draft.offeredSource)
          : null,
      offeredProductId: draft.offerType.includesProduct && !answeringAsSeller
          ? draft.offeredProductId
          : null,
      offeredProductName: draft.offerType.includesProduct
          ? draft.offeredProductName
          : '',
      offeredProductDescription: draft.offerType.includesProduct
          ? draft.offeredProductDescription
          : '',
      offeredProductCategory: draft.offerType.includesProduct
          ? draft.offeredProductCategory
          : null,
      offeredProductCondition: draft.offerType.includesProduct
          ? draft.offeredProductCondition
          : null,
      offeredProductEstimatedCents: draft.offerType.includesProduct
          ? draft.offeredProductEstimatedCents
          : 0,
      offeredProductImageUrls: draft.offerType.includesProduct
          ? draft.offeredProductImageUrls
          : const [],
      cashCents: draft.offerType.includesCash ? draft.cashCents : 0,
      message: draft.message,
      createdAt: now,
      updatedAt: now,
    );
    _proposals[index] = current.copyWith(
      status: ProposalStatus.countered,
      respondedAt: now,
      updatedAt: now,
    );
    _proposals = [counter, ..._proposals];
    return counter;
  }

  @override
  Future<void> respondProductProposal(
    String proposalId,
    ProposalStatus status, {
    String message = '',
  }) async {
    final index = _proposals.indexWhere(
      (proposal) => proposal.id == proposalId,
    );
    if (index == -1) throw StateError('Proposta não encontrada.');
    final current = _proposals[index];
    if (!current.canRespond(DemoData.userId)) {
      throw StateError('Somente o destinatário pode responder esta proposta.');
    }
    if (!current.status.isPending) {
      throw StateError('Esta proposta já foi respondida.');
    }
    _proposals[index] = current.copyWith(
      status: status,
      responseMessage: message,
      respondedAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> cancelProductProposal(String proposalId) async {
    final index = _proposals.indexWhere(
      (proposal) => proposal.id == proposalId,
    );
    if (index == -1) throw StateError('Proposta não encontrada.');
    final current = _proposals[index];
    if (!current.canCancel(DemoData.userId)) {
      throw StateError('Você não pode cancelar esta proposta.');
    }
    if (!current.status.isPending) {
      throw StateError('Esta proposta já foi respondida.');
    }
    _proposals[index] = current.copyWith(
      status: ProposalStatus.canceled,
      respondedAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<String> uploadProposalImage({
    required Uint8List bytes,
    required String extension,
  }) async {
    return 'data:image/$extension;base64,${base64Encode(bytes)}';
  }

  @override
  Future<VipSupplierDirectory> getVipSupplierDirectory() async {
    return VipSupplierDirectory(
      settings: DemoData.vipSupplierSettings,
      suppliers: DemoData.vipSuppliers.where((item) => item.isActive).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
    );
  }

  @override
  Future<String> importOpportunityAsProduct(
    String opportunityId, {
    int costCents = 0,
    int priceCents = 0,
  }) async {
    final opportunity = _opportunities
        .where((item) => item.id == opportunityId)
        .firstOrNull;
    if (opportunity == null) throw StateError('Oportunidade não encontrada.');
    final product = Product(
      id: _uuid.v4(),
      storeId: DemoData.storeId,
      name: opportunity.title,
      description: opportunity.description,
      category: 'Importado',
      imageUrl: opportunity.imageUrl,
      costCents: costCents,
      priceCents: priceCents > 0 ? priceCents : opportunity.priceCents,
      stockQuantity: 1,
    );
    _products = [product, ..._products];
    _opportunities = _opportunities
        .map(
          (item) => item.id == opportunityId
              ? item.copyWith(status: OpportunityStatus.saved)
              : item,
        )
        .toList();
    return product.id;
  }

  @override
  Future<DashboardStats> getDashboard({DateTime? from, DateTime? to}) async {
    final now = DateTime.now();
    final start = from ?? DateTime(now.year, now.month, 1);
    final end = to ?? DateTime(now.year, now.month + 1, 0, 23, 59);
    final monthSales = _sales
        .where((s) => !s.soldAt.isBefore(start) && !s.soldAt.isAfter(end))
        .toList();
    final revenue = monthSales.fold(0, (sum, s) => sum + s.totalCents);
    final cost = monthSales.fold(0, (sum, s) => sum + s.costCents);
    final stockValue = _products.fold(
      0,
      (sum, p) => sum + p.costCents * p.stockQuantity,
    );
    return DashboardStats(
      revenueCents: revenue,
      investmentCents: cost,
      stockValueCents: stockValue,
      soldCount: monthSales.fold(0, (sum, s) => sum + s.itemCount),
      profitCents: revenue - cost,
      goalCents: 500000,
      salesCount: monthSales.length,
      productsCount: _products.length,
      openFiadoCents: _fiados.fold(0, (sum, f) => sum + f.remainingCents),
      openServiceOrders: _serviceOrders
          .where((e) => e.status == ServiceOrderStatus.open)
          .length,
      activeWarranties: _warranties.where((e) => !e.isExpired).length,
      opportunitiesCount: _opportunities.length,
      periodStart: start,
      periodEnd: end,
    );
  }

  @override
  Future<List<ChartPoint>> getRevenueSeries({
    DateTime? from,
    DateTime? to,
  }) async {
    final start = from ?? DateTime.now().subtract(const Duration(days: 6));
    final end = to ?? DateTime.now();
    final days = end.difference(start).inDays + 1;
    return List.generate(days, (index) {
      final date = DateTime(start.year, start.month, start.day + index);
      final total = _sales
          .where(
            (s) =>
                s.soldAt.year == date.year &&
                s.soldAt.month == date.month &&
                s.soldAt.day == date.day,
          )
          .fold(0, (sum, s) => sum + s.totalCents);
      return ChartPoint(label: '${date.day}', valueCents: total);
    });
  }

  @override
  Future<int> getBusinessGoal(int year, int month) async {
    return _businessGoals['$year-$month'] ?? 0;
  }

  @override
  Future<void> setBusinessGoal(int year, int month, int goalCents) async {
    _businessGoals['$year-$month'] = goalCents;
  }

  @override
  Future<List<NotificationItem>> getNotifications() async =>
      List.unmodifiable(_notifications);

  @override
  Future<void> markNotificationRead(String id) async {
    final index = _notifications.indexWhere((e) => e.id == id);
    if (index == -1) return;
    _notifications[index] = _notifications[index].copyWith(read: true);
  }

  @override
  Future<void> markAllNotificationsRead() async {
    _notifications = _notifications.map((e) => e.copyWith(read: true)).toList();
  }

  final Map<String, dynamic> _notificationPreferences = {};

  @override
  Future<Map<String, dynamic>> getNotificationPreferences() async =>
      Map<String, dynamic>.from(_notificationPreferences);

  @override
  Future<void> saveNotificationPreferences(Map<String, dynamic> values) async {
    _notificationPreferences.addAll(values);
  }

  @override
  Future<List<Plan>> getPlans() async => DemoData.plans;

  @override
  Future<List<UsageSummary>> getUsage() async => DemoData.usage;

  @override
  Future<Subscription?> getSubscription() async => Subscription(
    id: 'sub-demo',
    storeId: DemoData.storeId,
    planId: 'plan-anual',
    status: 'active',
    startedAt: DateTime.now().subtract(const Duration(days: 30)),
    currentPeriodEnd: DateTime.now().add(const Duration(days: 335)),
  );

  @override
  Future<List<AssistantMessage>> getAssistantMessages() async =>
      List.unmodifiable(_assistantMessages);

  @override
  Future<AssistantMessage> sendAssistantMessage(String message) async {
    final userMessage = AssistantMessage(
      id: _uuid.v4(),
      role: AssistantRole.user,
      content: message,
      createdAt: DateTime.now(),
    );
    _assistantMessages = [..._assistantMessages, userMessage];
    await Future<void>.delayed(const Duration(milliseconds: 650));
    final reply = _buildAssistantReply(message);
    _assistantMessages = [..._assistantMessages, reply];
    return reply;
  }

  AssistantMessage _buildAssistantReply(String message) {
    final lower = message.toLowerCase();
    final content = switch (lower) {
      final m when m.contains('iphone 11') =>
        'Boa oportunidade. Se o aparelho estiver com bateria acima de 85% e Face ID funcionando, eu começaria oferecendo R\$ 480 e aceitaria até R\$ 560. Destaque que você paga à vista e resolve na hora.',
      final m when m.contains('troca') =>
        'Deixe claro o valor do seu aparelho e o quanto falta em dinheiro. Peça fotos do estado real e confirme IMEI antes de fechar. Uma contraproposta objetiva funciona melhor que justificar demais.',
      final m when m.contains('desconto') =>
        'Use o preço médio da região como âncora: “Vi modelos parecidos entre R\$ 650 e R\$ 720. Consigo fechar hoje por R\$ 550, pagando à vista.”',
      _ =>
        'Posso ajudar com três coisas: argumentos de negociação, contraproposta e resposta inicial. Me diga o modelo, o preço pedido e o estado do aparelho para eu montar a melhor abordagem.',
    };
    return AssistantMessage(
      id: _uuid.v4(),
      role: AssistantRole.assistant,
      content: content,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<ImeiValidation> validateImei(String imei) async {
    final digits = imei.replaceAll(RegExp(r'\D'), '');
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final regular = digits.length == 15 && digits.endsWith('8') == false;
    final result = regular
        ? 'IMEI regular. Nenhuma restrição de perda, roubo ou furto encontrada na base consultada.'
        : 'IMEI com restrição ou inválido. Não compre o aparelho sem antes confirmar a procedência.';
    _imeiHistory.insert(0, {
      'imei': digits,
      'result': result,
      'regular': regular,
      'created_at': DateTime.now().toIso8601String(),
    });
    return ImeiValidation(
      result: result,
      regular: regular,
      provider: 'demo',
      isFallback: true,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getImeiHistory() async {
    final seen = <String>{};
    return _imeiHistory.where((item) {
      final imei = item['imei'] as String? ?? '';
      return imei.isNotEmpty && seen.add(imei);
    }).toList();
  }

  @override
  Future<String> generateAdCopy({
    required String product,
    required String condition,
    required String price,
    required String platform,
    String? details,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    final safeDetails = (details == null || details.trim().isEmpty)
        ? ''
        : '\n\n$details';
    return '''$product — $condition

$price à vista, com procedência conferida e IMEI validado.

• Aparelho revisado e pronto para uso
• Aceito troca com volta em dinheiro
• Entrega combinada no WhatsApp
• Garantia de 30 dias$safeDetails

Chame no direct para ver fotos e combinar a entrega. $platform''';
  }

  @override
  Future<List<AdGeneration>> getAdGenerations() async =>
      List.unmodifiable(_adGenerations);

  @override
  Future<AdGeneration> saveAdGeneration(AdGeneration generation) async {
    _adGenerations.removeWhere((item) => item.id == generation.id);
    _adGenerations.insert(0, generation);
    return generation;
  }

  @override
  Future<void> deleteAdGeneration(String id) async {
    _adGenerations.removeWhere((item) => item.id == id);
  }

  @override
  Future<void> signOut() async {
    _assistantMessages = List.of(DemoData.assistantMessages);
  }
}
