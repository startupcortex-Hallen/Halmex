import 'dart:convert';

enum NegotiationMode { cashOnly, tradeOnly, tradePlusCash, openToOffers }

extension NegotiationModeX on NegotiationMode {
  String get label => switch (this) {
    NegotiationMode.cashOnly => 'Somente dinheiro',
    NegotiationMode.tradeOnly => 'Aceito troca por outro produto',
    NegotiationMode.tradePlusCash => 'Aceito troca + dinheiro (torna)',
    NegotiationMode.openToOffers => 'Aceito propostas',
  };

  String get shortLabel => switch (this) {
    NegotiationMode.cashOnly => 'Somente dinheiro',
    NegotiationMode.tradeOnly => 'Aceita troca',
    NegotiationMode.tradePlusCash => 'Troca + dinheiro',
    NegotiationMode.openToOffers => 'Aceita propostas',
  };

  String get description => switch (this) {
    NegotiationMode.cashOnly => 'O comprador paga apenas em dinheiro.',
    NegotiationMode.tradeOnly =>
      'Receba outro produto como pagamento, sem dinheiro.',
    NegotiationMode.tradePlusCash =>
      'Receba um produto e um valor em dinheiro para completar o negócio.',
    NegotiationMode.openToOffers =>
      'Aceite dinheiro, produto ou uma combinação personalizada.',
  };

  String get value => switch (this) {
    NegotiationMode.cashOnly => 'CASH_ONLY',
    NegotiationMode.tradeOnly => 'TRADE_ONLY',
    NegotiationMode.tradePlusCash => 'TRADE_PLUS_CASH',
    NegotiationMode.openToOffers => 'OPEN_TO_OFFERS',
  };

  bool get acceptsProduct => this != NegotiationMode.cashOnly;
  bool get acceptsCash => this != NegotiationMode.tradeOnly;

  static NegotiationMode fromValue(String? value) {
    return switch ((value ?? '').toUpperCase()) {
      'TRADE_ONLY' => NegotiationMode.tradeOnly,
      'TRADE_PLUS_CASH' => NegotiationMode.tradePlusCash,
      'OPEN_TO_OFFERS' => NegotiationMode.openToOffers,
      _ => NegotiationMode.cashOnly,
    };
  }
}

enum ProposalOfferType { cash, trade, tradePlusCash }

extension ProposalOfferTypeX on ProposalOfferType {
  String get label => switch (this) {
    ProposalOfferType.cash => 'Somente dinheiro',
    ProposalOfferType.trade => 'Somente produto',
    ProposalOfferType.tradePlusCash => 'Produto + dinheiro',
  };

  String get value => switch (this) {
    ProposalOfferType.cash => 'CASH',
    ProposalOfferType.trade => 'TRADE',
    ProposalOfferType.tradePlusCash => 'TRADE_PLUS_CASH',
  };

  bool get includesProduct => this != ProposalOfferType.cash;
  bool get includesCash => this != ProposalOfferType.trade;

  static ProposalOfferType fromValue(String? value) {
    return switch ((value ?? '').toUpperCase()) {
      'TRADE' => ProposalOfferType.trade,
      'TRADE_PLUS_CASH' => ProposalOfferType.tradePlusCash,
      _ => ProposalOfferType.cash,
    };
  }
}

class ProductNegotiation {
  const ProductNegotiation({
    this.mode = NegotiationMode.cashOnly,
    this.minCashCents = 0,
    this.acceptSameCategory = true,
    this.acceptOtherCategories = true,
    this.acceptedCategories = const [],
    this.acceptCustomProposals = false,
    this.notes = '',
  });

  final NegotiationMode mode;
  final int minCashCents;
  final bool acceptSameCategory;
  final bool acceptOtherCategories;
  final List<String> acceptedCategories;
  final bool acceptCustomProposals;
  final String notes;

  List<ProposalOfferType> get allowedOfferTypes => switch (mode) {
    NegotiationMode.cashOnly => const [ProposalOfferType.cash],
    NegotiationMode.tradeOnly => const [ProposalOfferType.trade],
    NegotiationMode.tradePlusCash => const [ProposalOfferType.tradePlusCash],
    NegotiationMode.openToOffers => const [
      ProposalOfferType.tradePlusCash,
      ProposalOfferType.trade,
      ProposalOfferType.cash,
    ],
  };

  bool allowsOffer(ProposalOfferType type) => allowedOfferTypes.contains(type);

  bool allowsCategory(String? offeredCategory, {String? targetCategory}) {
    if (!mode.acceptsProduct) return false;
    final offered = (offeredCategory ?? '').trim().toLowerCase();
    final target = (targetCategory ?? '').trim().toLowerCase();
    final same = offered.isNotEmpty && target.isNotEmpty && offered == target;
    if (same && acceptSameCategory) return true;
    if (!same && acceptOtherCategories) return true;
    return acceptedCategories.any(
      (category) =>
          category.trim().toLowerCase() == offered && offered.isNotEmpty,
    );
  }

  bool get hasAnyCategoryRule =>
      acceptSameCategory ||
      acceptOtherCategories ||
      acceptedCategories.isNotEmpty;

  ProductNegotiation copyWith({
    NegotiationMode? mode,
    int? minCashCents,
    bool? acceptSameCategory,
    bool? acceptOtherCategories,
    List<String>? acceptedCategories,
    bool? acceptCustomProposals,
    String? notes,
  }) {
    return ProductNegotiation(
      mode: mode ?? this.mode,
      minCashCents: minCashCents ?? this.minCashCents,
      acceptSameCategory: acceptSameCategory ?? this.acceptSameCategory,
      acceptOtherCategories:
          acceptOtherCategories ?? this.acceptOtherCategories,
      acceptedCategories: acceptedCategories ?? this.acceptedCategories,
      acceptCustomProposals:
          acceptCustomProposals ?? this.acceptCustomProposals,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toMap() => {
    'negotiation_mode': mode.value,
    'trade_min_cash_cents': minCashCents,
    'trade_accept_same_category': acceptSameCategory,
    'trade_accept_other_categories': acceptOtherCategories,
    'trade_accepted_categories': acceptedCategories,
    'trade_accept_custom_proposals': acceptCustomProposals,
    'trade_notes': notes,
  };

  factory ProductNegotiation.fromMap(Map<String, dynamic> map) {
    return ProductNegotiation(
      mode: NegotiationModeX.fromValue(map['negotiation_mode'] as String?),
      minCashCents: (map['trade_min_cash_cents'] as num?)?.toInt() ?? 0,
      acceptSameCategory: map['trade_accept_same_category'] as bool? ?? true,
      acceptOtherCategories:
          map['trade_accept_other_categories'] as bool? ?? true,
      acceptedCategories: _categoryList(map['trade_accepted_categories']),
      acceptCustomProposals:
          map['trade_accept_custom_proposals'] as bool? ?? false,
      notes: map['trade_notes'] as String? ?? '',
    );
  }

  static List<String> _categoryList(dynamic value) {
    dynamic decoded = value;
    if (value is String && value.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(value);
      } catch (_) {
        decoded = null;
      }
    }
    if (decoded is List) {
      return decoded
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }
}
