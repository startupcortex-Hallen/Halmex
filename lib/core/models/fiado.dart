enum FiadoStatus { open, partial, paid, overdue, canceled }

extension FiadoStatusX on FiadoStatus {
  String get label => switch (this) {
        FiadoStatus.open => 'Em aberto',
        FiadoStatus.partial => 'Parcial',
        FiadoStatus.paid => 'Quitado',
        FiadoStatus.overdue => 'Atrasado',
        FiadoStatus.canceled => 'Cancelado',
      };

  String get value => name.toUpperCase();

  static FiadoStatus fromValue(String? value) {
    return FiadoStatus.values.firstWhere(
      (e) => e.value == value || e.name == value,
      orElse: () => FiadoStatus.open,
    );
  }
}

class FiadoInstallment {
  const FiadoInstallment({
    required this.id,
    required this.number,
    required this.dueDate,
    required this.amountCents,
    this.paidCents = 0,
    this.paidAt,
  });

  final String id;
  final int number;
  final DateTime dueDate;
  final int amountCents;
  final int paidCents;
  final DateTime? paidAt;

  int get remainingCents => (amountCents - paidCents).clamp(0, amountCents);
  bool get isPaid => remainingCents <= 0;
  bool get isOverdue => !isPaid && dueDate.isBefore(DateTime.now());

  Map<String, dynamic> toMap() => {
        'id': id,
        'number': number,
        'due_date': dueDate.toIso8601String(),
        'amount_cents': amountCents,
        'paid_cents': paidCents,
        'paid_at': paidAt?.toIso8601String(),
      };

  factory FiadoInstallment.fromMap(Map<String, dynamic> map) => FiadoInstallment(
        id: map['id'] as String,
        number: (map['number'] as num?)?.toInt() ?? 1,
        dueDate: DateTime.tryParse(map['due_date'] as String? ?? '') ?? DateTime.now(),
        amountCents: (map['amount_cents'] as num?)?.toInt() ?? 0,
        paidCents: (map['paid_cents'] as num?)?.toInt() ?? 0,
        paidAt: DateTime.tryParse(map['paid_at'] as String? ?? ''),
      );
}

class Fiado {
  const Fiado({
    required this.id,
    required this.storeId,
    required this.customerId,
    required this.customerName,
    required this.totalCents,
    required this.paidCents,
    required this.status,
    required this.createdAt,
    required this.installments,
    this.customerPhone,
    this.description = '',
    this.saleId,
  });

  final String id;
  final String storeId;
  final String customerId;
  final String customerName;
  final String? customerPhone;
  final int totalCents;
  final int paidCents;
  final FiadoStatus status;
  final DateTime createdAt;
  final List<FiadoInstallment> installments;
  final String description;
  final String? saleId;

  int get remainingCents => (totalCents - paidCents).clamp(0, totalCents);
  double get progress => totalCents == 0 ? 0 : paidCents / totalCents;
  DateTime? get nextDueDate {
    final pending = installments.where((e) => !e.isPaid).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return pending.isEmpty ? null : pending.first.dueDate;
  }

  bool get isOverdue => installments.any((e) => e.isOverdue);

  Fiado copyWith({
    String? id,
    String? storeId,
    String? customerId,
    String? customerName,
    String? customerPhone,
    int? totalCents,
    int? paidCents,
    FiadoStatus? status,
    DateTime? createdAt,
    List<FiadoInstallment>? installments,
    String? description,
    String? saleId,
  }) {
    return Fiado(
      id: id ?? this.id,
      storeId: storeId ?? this.storeId,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      totalCents: totalCents ?? this.totalCents,
      paidCents: paidCents ?? this.paidCents,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      installments: installments ?? this.installments,
      description: description ?? this.description,
      saleId: saleId ?? this.saleId,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'store_id': storeId,
        'customer_id': customerId.trim().isEmpty ? null : customerId,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'total_cents': totalCents,
        'paid_cents': paidCents,
        'status': status.value,
        'description': description,
        'sale_id': (saleId ?? '').trim().isEmpty ? null : saleId,
      };

  factory Fiado.fromMap(Map<String, dynamic> map, {List<FiadoInstallment>? installments}) {
    return Fiado(
      id: map['id'] as String,
      storeId: map['store_id'] as String,
      customerId: map['customer_id'] as String? ?? '',
      customerName: map['customer_name'] as String? ?? 'Cliente',
      customerPhone: map['customer_phone'] as String?,
      totalCents: (map['total_cents'] as num?)?.toInt() ?? 0,
      paidCents: (map['paid_cents'] as num?)?.toInt() ?? 0,
      status: FiadoStatusX.fromValue(map['status'] as String?),
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ?? DateTime.now(),
      installments: installments ?? const [],
      description: map['description'] as String? ?? '',
      saleId: map['sale_id'] as String?,
    );
  }
}
