enum WarrantyStatus { active, expiring, expired, canceled }

extension WarrantyStatusX on WarrantyStatus {
  String get label => switch (this) {
        WarrantyStatus.active => 'Ativa',
        WarrantyStatus.expiring => 'Vencendo',
        WarrantyStatus.expired => 'Expirada',
        WarrantyStatus.canceled => 'Cancelada',
      };

  String get value => name.toUpperCase();
}

class Warranty {
  const Warranty({
    required this.id,
    required this.storeId,
    required this.customerName,
    required this.productName,
    required this.startsAt,
    required this.endsAt,
    this.customerPhone,
    this.saleId,
    this.serviceOrderId,
    this.terms = '',
    this.status = WarrantyStatus.active,
  });

  final String id;
  final String storeId;
  final String customerName;
  final String? customerPhone;
  final String productName;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? saleId;
  final String? serviceOrderId;
  final String terms;
  final WarrantyStatus status;

  int get daysRemaining => endsAt.difference(DateTime.now()).inDays;
  bool get isExpiring => daysRemaining >= 0 && daysRemaining <= 7;
  bool get isExpired => endsAt.isBefore(DateTime.now());

  WarrantyStatus get computedStatus {
    if (status == WarrantyStatus.canceled) return status;
    if (isExpired) return WarrantyStatus.expired;
    if (isExpiring) return WarrantyStatus.expiring;
    return WarrantyStatus.active;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'store_id': storeId,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'product_name': productName,
        'starts_at': startsAt.toIso8601String(),
        'ends_at': endsAt.toIso8601String(),
        'sale_id': saleId,
        'service_order_id': serviceOrderId,
        'terms': terms,
        'status': status.value,
      };

  factory Warranty.fromMap(Map<String, dynamic> map) => Warranty(
        id: map['id'] as String,
        storeId: map['store_id'] as String,
        customerName: map['customer_name'] as String? ?? '',
        customerPhone: map['customer_phone'] as String?,
        productName: map['product_name'] as String? ?? '',
        startsAt: DateTime.tryParse(map['starts_at'] as String? ?? '') ?? DateTime.now(),
        endsAt: DateTime.tryParse(map['ends_at'] as String? ?? '') ?? DateTime.now(),
        saleId: map['sale_id'] as String?,
        serviceOrderId: map['service_order_id'] as String?,
        terms: map['terms'] as String? ?? '',
        status: WarrantyStatus.values.firstWhere(
          (e) => e.value == map['status'],
          orElse: () => WarrantyStatus.active,
        ),
      );
}
