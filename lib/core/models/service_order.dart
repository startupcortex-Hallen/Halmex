enum ServiceOrderStatus { open, ready, delivered, late, canceled }

extension ServiceOrderStatusX on ServiceOrderStatus {
  String get label => switch (this) {
        ServiceOrderStatus.open => 'Aberta',
        ServiceOrderStatus.ready => 'Pronta',
        ServiceOrderStatus.delivered => 'Entregue',
        ServiceOrderStatus.late => 'Atrasada',
        ServiceOrderStatus.canceled => 'Cancelada',
      };

  String get value => name.toUpperCase();

  static ServiceOrderStatus fromValue(String? value) {
    return ServiceOrderStatus.values.firstWhere(
      (e) => e.value == value || e.name == value,
      orElse: () => ServiceOrderStatus.open,
    );
  }
}

class ServiceOrder {
  const ServiceOrder({
    required this.id,
    required this.storeId,
    required this.customerName,
    required this.device,
    required this.serviceDescription,
    required this.status,
    required this.openedAt,
    this.customerPhone,
    this.customerDocument,
    this.imei,
    this.entryCondition,
    this.estimatedDelivery,
    this.serviceValueCents = 0,
    this.partsCostCents = 0,
    this.notes = '',
    this.deliveredAt,
  });

  final String id;
  final String storeId;
  final String customerName;
  final String? customerPhone;
  final String? customerDocument;
  final String device;
  final String? imei;
  final String serviceDescription;
  final String? entryCondition;
  final ServiceOrderStatus status;
  final DateTime openedAt;
  final DateTime? estimatedDelivery;
  final int serviceValueCents;
  final int partsCostCents;
  final String notes;
  final DateTime? deliveredAt;

  int get totalCents => serviceValueCents + partsCostCents;
  bool get isLate =>
      status == ServiceOrderStatus.open &&
      estimatedDelivery != null &&
      estimatedDelivery!.isBefore(DateTime.now());

  ServiceOrder copyWith({
    String? id,
    String? storeId,
    String? customerName,
    String? customerPhone,
    String? customerDocument,
    String? device,
    String? imei,
    String? serviceDescription,
    String? entryCondition,
    ServiceOrderStatus? status,
    DateTime? openedAt,
    DateTime? estimatedDelivery,
    int? serviceValueCents,
    int? partsCostCents,
    String? notes,
    DateTime? deliveredAt,
  }) {
    return ServiceOrder(
      id: id ?? this.id,
      storeId: storeId ?? this.storeId,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      customerDocument: customerDocument ?? this.customerDocument,
      device: device ?? this.device,
      imei: imei ?? this.imei,
      serviceDescription: serviceDescription ?? this.serviceDescription,
      entryCondition: entryCondition ?? this.entryCondition,
      status: status ?? this.status,
      openedAt: openedAt ?? this.openedAt,
      estimatedDelivery: estimatedDelivery ?? this.estimatedDelivery,
      serviceValueCents: serviceValueCents ?? this.serviceValueCents,
      partsCostCents: partsCostCents ?? this.partsCostCents,
      notes: notes ?? this.notes,
      deliveredAt: deliveredAt ?? this.deliveredAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'store_id': storeId,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'customer_document': customerDocument,
        'device': device,
        'imei': imei,
        'service_description': serviceDescription,
        'entry_condition': entryCondition,
        'status': status.value,
        'opened_at': openedAt.toIso8601String(),
        'estimated_delivery': estimatedDelivery?.toIso8601String(),
        'service_value_cents': serviceValueCents,
        'parts_cost_cents': partsCostCents,
        'notes': notes,
        'delivered_at': deliveredAt?.toIso8601String(),
      };

  factory ServiceOrder.fromMap(Map<String, dynamic> map) => ServiceOrder(
        id: map['id'] as String,
        storeId: map['store_id'] as String,
        customerName: map['customer_name'] as String? ?? '',
        customerPhone: map['customer_phone'] as String?,
        customerDocument: map['customer_document'] as String?,
        device: map['device'] as String? ?? '',
        imei: map['imei'] as String?,
        serviceDescription: map['service_description'] as String? ?? '',
        entryCondition: map['entry_condition'] as String?,
        status: ServiceOrderStatusX.fromValue(map['status'] as String?),
        openedAt: DateTime.tryParse(map['opened_at'] as String? ?? '') ?? DateTime.now(),
        estimatedDelivery: DateTime.tryParse(map['estimated_delivery'] as String? ?? ''),
        serviceValueCents: (map['service_value_cents'] as num?)?.toInt() ?? 0,
        partsCostCents: (map['parts_cost_cents'] as num?)?.toInt() ?? 0,
        notes: map['notes'] as String? ?? '',
        deliveredAt: DateTime.tryParse(map['delivered_at'] as String? ?? ''),
      );
}
