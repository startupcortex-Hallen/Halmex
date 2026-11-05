enum SalePaymentType { cash, fiado, cashAndTrade }

extension SalePaymentTypeX on SalePaymentType {
  String get label => switch (this) {
        SalePaymentType.cash => 'À vista',
        SalePaymentType.fiado => 'Fiado (a prazo)',
        SalePaymentType.cashAndTrade => 'Dinheiro + Item',
      };

  String get value => switch (this) {
        SalePaymentType.cash => 'CASH',
        SalePaymentType.fiado => 'FIADO',
        SalePaymentType.cashAndTrade => 'CASH_AND_TRADE',
      };

  static SalePaymentType fromValue(String? value) {
    return switch (value) {
      'FIADO' => SalePaymentType.fiado,
      'CASH_AND_TRADE' => SalePaymentType.cashAndTrade,
      _ => SalePaymentType.cash,
    };
  }
}

enum SaleStatus { completed, pending, canceled }

class SaleItem {
  const SaleItem({
    required this.id,
    required this.saleId,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPriceCents,
    required this.unitCostCents,
    this.imageUrl,
  });

  final String id;
  final String saleId;
  final String productId;
  final String productName;
  final int quantity;
  final int unitPriceCents;
  final int unitCostCents;
  final String? imageUrl;

  int get totalCents => unitPriceCents * quantity;
  int get profitCents => (unitPriceCents - unitCostCents) * quantity;

  Map<String, dynamic> toMap() => {
        'id': id,
        'sale_id': saleId,
        'product_id': productId,
        'product_name': productName,
        'quantity': quantity,
        'unit_price_cents': unitPriceCents,
        'unit_cost_cents': unitCostCents,
        'image_url': imageUrl,
      };

  factory SaleItem.fromMap(Map<String, dynamic> map) => SaleItem(
        id: map['id'] as String,
        saleId: map['sale_id'] as String,
        productId: map['product_id'] as String,
        productName: map['product_name'] as String? ?? '',
        quantity: (map['quantity'] as num?)?.toInt() ?? 1,
        unitPriceCents: (map['unit_price_cents'] as num?)?.toInt() ?? 0,
        unitCostCents: (map['unit_cost_cents'] as num?)?.toInt() ?? 0,
        imageUrl: map['image_url'] as String?,
      );
}

class Sale {
  const Sale({
    required this.id,
    required this.storeId,
    required this.customerName,
    required this.items,
    required this.paymentType,
    required this.status,
    required this.totalCents,
    required this.costCents,
    required this.soldAt,
    this.customerId = '',
    this.customerPhone,
    this.deliveryType = 'pickup',
    this.warrantyDays = 0,
    this.notes = '',
    this.dueDate,
    this.installments = 1,
    this.clientMutationId,
  });

  final String id;
  final String storeId;
  final String customerId;
  final String customerName;
  final String? customerPhone;
  final List<SaleItem> items;
  final SalePaymentType paymentType;
  final SaleStatus status;
  final int totalCents;
  final int costCents;
  final DateTime soldAt;
  final String deliveryType;
  final int warrantyDays;
  final String notes;
  final DateTime? dueDate;
  final int installments;
  final String? clientMutationId;

  int get profitCents => totalCents - costCents;
  double get marginPercent => totalCents == 0 ? 0 : (profitCents / totalCents) * 100;
  int get itemCount => items.fold(0, (sum, item) => sum + item.quantity);

  Sale copyWith({
    String? id,
    String? storeId,
    String? customerId,
    String? customerName,
    String? customerPhone,
    List<SaleItem>? items,
    SalePaymentType? paymentType,
    SaleStatus? status,
    int? totalCents,
    int? costCents,
    DateTime? soldAt,
    String? deliveryType,
    int? warrantyDays,
    String? notes,
    DateTime? dueDate,
    int? installments,
    String? clientMutationId,
  }) {
    return Sale(
      id: id ?? this.id,
      storeId: storeId ?? this.storeId,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      items: items ?? this.items,
      paymentType: paymentType ?? this.paymentType,
      status: status ?? this.status,
      totalCents: totalCents ?? this.totalCents,
      costCents: costCents ?? this.costCents,
      soldAt: soldAt ?? this.soldAt,
      deliveryType: deliveryType ?? this.deliveryType,
      warrantyDays: warrantyDays ?? this.warrantyDays,
      notes: notes ?? this.notes,
      dueDate: dueDate ?? this.dueDate,
      installments: installments ?? this.installments,
      clientMutationId: clientMutationId ?? this.clientMutationId,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'store_id': storeId,
        'customer_id': customerId,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'payment_type': paymentType.value,
        'status': status.name.toUpperCase(),
        'total_cents': totalCents,
        'cost_cents': costCents,
        'sold_at': soldAt.toIso8601String(),
        'delivery_type': deliveryType,
        'warranty_days': warrantyDays,
        'notes': notes,
        'due_date': dueDate?.toIso8601String(),
        'installments': installments,
        'client_mutation_id': clientMutationId,
      };

  factory Sale.fromMap(Map<String, dynamic> map, {List<SaleItem>? items}) {
    return Sale(
      id: map['id'] as String,
      storeId: map['store_id'] as String,
      customerId: map['customer_id'] as String? ?? '',
      customerName: map['customer_name'] as String? ?? 'Cliente',
      customerPhone: map['customer_phone'] as String?,
      items: items ?? const [],
      paymentType: SalePaymentTypeX.fromValue(map['payment_type'] as String?),
      status: SaleStatus.values.firstWhere(
        (e) => e.name.toUpperCase() == map['status'],
        orElse: () => SaleStatus.completed,
      ),
      totalCents: (map['total_cents'] as num?)?.toInt() ?? 0,
      costCents: (map['cost_cents'] as num?)?.toInt() ?? 0,
      soldAt: DateTime.tryParse(map['sold_at'] as String? ?? '') ?? DateTime.now(),
      deliveryType: map['delivery_type'] as String? ?? 'pickup',
      warrantyDays: (map['warranty_days'] as num?)?.toInt() ?? 0,
      notes: map['notes'] as String? ?? '',
      dueDate: DateTime.tryParse(map['due_date'] as String? ?? ''),
      installments: (map['installments'] as num?)?.toInt() ?? 1,
      clientMutationId: map['client_mutation_id'] as String?,
    );
  }
}
