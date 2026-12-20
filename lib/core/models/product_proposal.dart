import 'product_negotiation.dart';

enum ProposalStatus { pending, accepted, rejected, canceled, countered }

extension ProposalStatusX on ProposalStatus {
  String get label => switch (this) {
    ProposalStatus.pending => 'Aguardando resposta',
    ProposalStatus.accepted => 'Aceita',
    ProposalStatus.rejected => 'Recusada',
    ProposalStatus.canceled => 'Cancelada',
    ProposalStatus.countered => 'Contraproposta enviada',
  };

  String get value => switch (this) {
    ProposalStatus.pending => 'PENDING',
    ProposalStatus.accepted => 'ACCEPTED',
    ProposalStatus.rejected => 'REJECTED',
    ProposalStatus.canceled => 'CANCELED',
    ProposalStatus.countered => 'COUNTERED',
  };

  bool get isPending => this == ProposalStatus.pending;
  bool get isFinal =>
      this == ProposalStatus.accepted ||
      this == ProposalStatus.rejected ||
      this == ProposalStatus.canceled;

  static ProposalStatus fromValue(String? value) {
    return switch ((value ?? '').toUpperCase()) {
      'ACCEPTED' => ProposalStatus.accepted,
      'REJECTED' => ProposalStatus.rejected,
      'CANCELED' => ProposalStatus.canceled,
      'COUNTERED' => ProposalStatus.countered,
      _ => ProposalStatus.pending,
    };
  }
}

enum ProposalSenderRole { buyer, seller }

extension ProposalSenderRoleX on ProposalSenderRole {
  String get value => this == ProposalSenderRole.buyer ? 'BUYER' : 'SELLER';

  String get label => this == ProposalSenderRole.buyer
      ? 'Comprador'
      : 'Vendedor';

  static ProposalSenderRole fromValue(String? value) {
    return switch ((value ?? '').toUpperCase()) {
      'SELLER' => ProposalSenderRole.seller,
      _ => ProposalSenderRole.buyer,
    };
  }
}

enum ProposalEventType { created, countered, accepted, rejected, canceled }

extension ProposalEventTypeX on ProposalEventType {
  String get value => switch (this) {
    ProposalEventType.created => 'CREATED',
    ProposalEventType.countered => 'COUNTERED',
    ProposalEventType.accepted => 'ACCEPTED',
    ProposalEventType.rejected => 'REJECTED',
    ProposalEventType.canceled => 'CANCELED',
  };

  String get label => switch (this) {
    ProposalEventType.created => 'Proposta enviada',
    ProposalEventType.countered => 'Contraproposta enviada',
    ProposalEventType.accepted => 'Proposta aceita',
    ProposalEventType.rejected => 'Proposta recusada',
    ProposalEventType.canceled => 'Proposta cancelada',
  };

  static ProposalEventType fromValue(String? value) {
    return switch ((value ?? '').toUpperCase()) {
      'COUNTERED' => ProposalEventType.countered,
      'ACCEPTED' => ProposalEventType.accepted,
      'REJECTED' => ProposalEventType.rejected,
      'CANCELED' => ProposalEventType.canceled,
      _ => ProposalEventType.created,
    };
  }
}

enum OfferedProductSource { halmex, external }

extension OfferedProductSourceX on OfferedProductSource {
  String get value =>
      this == OfferedProductSource.halmex ? 'HALMEX' : 'EXTERNAL';

  String get label => this == OfferedProductSource.halmex
      ? 'Produto do Halmex'
      : 'Produto externo';

  static OfferedProductSource? fromValue(String? value) {
    return switch ((value ?? '').toUpperCase()) {
      'HALMEX' => OfferedProductSource.halmex,
      'EXTERNAL' => OfferedProductSource.external,
      _ => null,
    };
  }
}

class ProductProposalDraft {
  const ProductProposalDraft({
    required this.productId,
    required this.offerType,
    this.offeredSource,
    this.offeredProductId,
    this.offeredProductName = '',
    this.offeredProductDescription = '',
    this.offeredProductCategory,
    this.offeredProductCondition = 'Usado',
    this.offeredProductEstimatedCents = 0,
    this.offeredProductImageUrls = const [],
    this.cashCents = 0,
    this.message = '',
  });

  final String productId;
  final ProposalOfferType offerType;
  final OfferedProductSource? offeredSource;
  final String? offeredProductId;
  final String offeredProductName;
  final String offeredProductDescription;
  final String? offeredProductCategory;
  final String offeredProductCondition;
  final int offeredProductEstimatedCents;
  final List<String> offeredProductImageUrls;
  final int cashCents;
  final String message;
}

class ProductProposal {
  const ProductProposal({
    required this.id,
    required this.storeId,
    this.threadId = '',
    this.parentProposalId,
    this.senderRole = ProposalSenderRole.buyer,
    this.offerRound = 1,
    this.productId,
    this.productTitle = '',
    this.productPriceCents = 0,
    this.productImageUrl,
    required this.buyerUserId,
    this.buyerName = '',
    this.buyerPhone,
    this.buyerEmail,
    this.buyerStoreId,
    this.buyerStoreName = '',
    required this.offerType,
    this.offeredSource,
    this.offeredProductId,
    this.offeredProductName = '',
    this.offeredProductDescription = '',
    this.offeredProductCategory,
    this.offeredProductCondition,
    this.offeredProductEstimatedCents = 0,
    this.offeredProductImageUrls = const [],
    this.cashCents = 0,
    this.message = '',
    this.status = ProposalStatus.pending,
    this.responseMessage = '',
    this.respondedAt,
    this.createdAt,
    this.updatedAt,
  });

  final String id;

  /// Identificador da thread de negociação (raiz da conversa).
  final String threadId;

  /// Proposta que originou esta contraproposta (null na proposta inicial).
  final String? parentProposalId;

  /// Quem enviou esta oferta: comprador ou vendedor.
  final ProposalSenderRole senderRole;

  /// Rodada da negociação: 1 = proposta inicial, 2+ = contrapropostas.
  final int offerRound;

  final String storeId;
  final String? productId;
  final String productTitle;
  final int productPriceCents;
  final String? productImageUrl;
  final String buyerUserId;
  final String buyerName;
  final String? buyerPhone;
  final String? buyerEmail;
  final String? buyerStoreId;
  final String buyerStoreName;
  final ProposalOfferType offerType;
  final OfferedProductSource? offeredSource;
  final String? offeredProductId;
  final String offeredProductName;
  final String offeredProductDescription;
  final String? offeredProductCategory;
  final String? offeredProductCondition;
  final int offeredProductEstimatedCents;
  final List<String> offeredProductImageUrls;
  final int cashCents;
  final String message;
  final ProposalStatus status;
  final String responseMessage;
  final DateTime? respondedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get effectiveThreadId => threadId.isEmpty ? id : threadId;

  bool get isCounterProposal => offerRound > 1 || parentProposalId != null;

  int get offeredTotalCents {
    final productTotal = offerType.includesProduct
        ? offeredProductEstimatedCents
        : 0;
    final cashTotal = offerType.includesCash ? cashCents : 0;
    return productTotal + cashTotal;
  }

  int get differenceCents => productPriceCents - offeredTotalCents;

  bool get hasOfferedProduct =>
      offerType.includesProduct && offeredProductName.trim().isNotEmpty;

  bool isSentBy(String? userId) => userId != null && buyerUserId == userId;

  /// O usuário é quem enviou a oferta pendente atual?
  bool sentCurrentOfferBy(String? userId) {
    if (userId == null) return false;
    final iAmBuyer = buyerUserId == userId;
    return switch (senderRole) {
      ProposalSenderRole.buyer => iAmBuyer,
      ProposalSenderRole.seller => !iAmBuyer,
    };
  }

  /// O usuário é quem deve responder a esta oferta (o outro lado da mesa)?
  bool canRespond(String? userId) {
    if (userId == null) return false;
    return !sentCurrentOfferBy(userId);
  }

  bool canCancel(String? userId) {
    if (userId == null) return false;
    return sentCurrentOfferBy(userId);
  }

  DateTime? get lastActivityAt => updatedAt ?? respondedAt ?? createdAt;

  ProductProposal copyWith({
    ProposalStatus? status,
    String? responseMessage,
    DateTime? respondedAt,
    DateTime? updatedAt,
    int? offerRound,
  }) {
    return ProductProposal(
      id: id,
      threadId: threadId,
      parentProposalId: parentProposalId,
      senderRole: senderRole,
      offerRound: offerRound ?? this.offerRound,
      storeId: storeId,
      productId: productId,
      productTitle: productTitle,
      productPriceCents: productPriceCents,
      productImageUrl: productImageUrl,
      buyerUserId: buyerUserId,
      buyerName: buyerName,
      buyerPhone: buyerPhone,
      buyerEmail: buyerEmail,
      buyerStoreId: buyerStoreId,
      buyerStoreName: buyerStoreName,
      offerType: offerType,
      offeredSource: offeredSource,
      offeredProductId: offeredProductId,
      offeredProductName: offeredProductName,
      offeredProductDescription: offeredProductDescription,
      offeredProductCategory: offeredProductCategory,
      offeredProductCondition: offeredProductCondition,
      offeredProductEstimatedCents: offeredProductEstimatedCents,
      offeredProductImageUrls: offeredProductImageUrls,
      cashCents: cashCents,
      message: message,
      status: status ?? this.status,
      responseMessage: responseMessage ?? this.responseMessage,
      respondedAt: respondedAt ?? this.respondedAt,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory ProductProposal.fromMap(Map<String, dynamic> map) {
    final id = map['id'] as String;
    return ProductProposal(
      id: id,
      threadId: map['thread_id'] as String? ?? id,
      parentProposalId: map['parent_proposal_id'] as String?,
      senderRole: ProposalSenderRoleX.fromValue(
        map['sender_role'] as String?,
      ),
      offerRound: (map['offer_round'] as num?)?.toInt() ?? 1,
      storeId: map['store_id'] as String? ?? '',
      productId: map['product_id'] as String?,
      productTitle: map['product_title'] as String? ?? '',
      productPriceCents: (map['product_price_cents'] as num?)?.toInt() ?? 0,
      productImageUrl: map['product_image_url'] as String?,
      buyerUserId: map['buyer_user_id'] as String? ?? '',
      buyerName: map['buyer_name'] as String? ?? 'Usuário',
      buyerPhone: map['buyer_phone'] as String?,
      buyerEmail: map['buyer_email'] as String?,
      buyerStoreId: map['buyer_store_id'] as String?,
      buyerStoreName: map['buyer_store_name'] as String? ?? '',
      offerType: ProposalOfferTypeX.fromValue(map['offer_type'] as String?),
      offeredSource: OfferedProductSourceX.fromValue(
        map['offered_product_source'] as String?,
      ),
      offeredProductId: map['offered_product_id'] as String?,
      offeredProductName: map['offered_product_name'] as String? ?? '',
      offeredProductDescription:
          map['offered_product_description'] as String? ?? '',
      offeredProductCategory: map['offered_product_category'] as String?,
      offeredProductCondition: map['offered_product_condition'] as String?,
      offeredProductEstimatedCents:
          (map['offered_product_estimated_cents'] as num?)?.toInt() ?? 0,
      offeredProductImageUrls: _stringList(map['offered_product_image_urls']),
      cashCents: (map['cash_cents'] as num?)?.toInt() ?? 0,
      message: map['message'] as String? ?? '',
      status: ProposalStatusX.fromValue(map['status'] as String?),
      responseMessage: map['response_message'] as String? ?? '',
      respondedAt: DateTime.tryParse(map['responded_at'] as String? ?? ''),
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
      updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? ''),
    );
  }

  static List<String> _stringList(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e.toString())
          .where((e) => e.trim().isNotEmpty)
          .toList();
    }
    return const [];
  }
}

class ProductProposalEvent {
  const ProductProposalEvent({
    required this.id,
    required this.threadId,
    this.proposalId,
    required this.eventType,
    this.actorRole,
    this.actorUserId,
    this.message = '',
    this.createdAt,
  });

  final String id;
  final String threadId;
  final String? proposalId;
  final ProposalEventType eventType;
  final ProposalSenderRole? actorRole;
  final String? actorUserId;
  final String message;
  final DateTime? createdAt;

  factory ProductProposalEvent.fromMap(Map<String, dynamic> map) {
    final rawRole = (map['actor_role'] as String? ?? '').toUpperCase();
    return ProductProposalEvent(
      id: map['id'] as String,
      threadId: map['thread_id'] as String? ?? '',
      proposalId: map['proposal_id'] as String?,
      eventType: ProposalEventTypeX.fromValue(map['event_type'] as String?),
      actorRole: rawRole == 'BUYER' || rawRole == 'SELLER'
          ? ProposalSenderRoleX.fromValue(rawRole)
          : null,
      actorUserId: map['actor_user_id'] as String?,
      message: map['message'] as String? ?? '',
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
    );
  }
}

class ProposalThread {
  const ProposalThread({required this.proposals, this.events = const []});

  /// Propostas da thread em ordem de rodada (proposta inicial primeiro).
  final List<ProductProposal> proposals;

  /// Histórico de eventos em ordem cronológica.
  final List<ProductProposalEvent> events;

  ProductProposal? get root => proposals.isEmpty ? null : proposals.first;

  ProductProposal? get latest => proposals.isEmpty ? null : proposals.last;

  ProductProposal? get pending {
    for (final proposal in proposals.reversed) {
      if (proposal.status.isPending) return proposal;
    }
    return null;
  }
}

/// Retorna apenas a proposta mais recente de cada thread de negociação.
List<ProductProposal> latestProposalsByThread(
  Iterable<ProductProposal> proposals,
) {
  final latestByThread = <String, ProductProposal>{};
  for (final proposal in proposals) {
    final key = proposal.effectiveThreadId;
    final current = latestByThread[key];
    if (current == null || _isNewer(proposal, current)) {
      latestByThread[key] = proposal;
    }
  }
  final list = latestByThread.values.toList();
  list.sort((a, b) {
    final aDate = a.lastActivityAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final bDate = b.lastActivityAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    return bDate.compareTo(aDate);
  });
  return list;
}

bool _isNewer(ProductProposal candidate, ProductProposal current) {
  if (candidate.offerRound != current.offerRound) {
    return candidate.offerRound > current.offerRound;
  }
  final candidateDate = candidate.createdAt;
  final currentDate = current.createdAt;
  if (candidateDate != null && currentDate != null) {
    final compare = candidateDate.compareTo(currentDate);
    if (compare != 0) return compare > 0;
  }
  return candidate.id.compareTo(current.id) > 0;
}
