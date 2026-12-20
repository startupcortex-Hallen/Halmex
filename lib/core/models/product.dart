import 'product_negotiation.dart';

enum ProductStatus { available, reserved, unavailable, sold }

extension ProductStatusX on ProductStatus {
  String get label => switch (this) {
    ProductStatus.available => 'Disponível',
    ProductStatus.reserved => 'Reservado',
    ProductStatus.unavailable => 'Indisponível',
    ProductStatus.sold => 'Vendido',
  };

  String get value => name.toUpperCase();

  static ProductStatus fromValue(String? value) {
    return ProductStatus.values.firstWhere(
      (e) => e.value == value || e.name == value,
      orElse: () => ProductStatus.available,
    );
  }
}

class ProductExpense {
  const ProductExpense({required this.description, required this.amountCents});

  final String description;
  final int amountCents;

  Map<String, dynamic> toMap() => {
    'description': description,
    'amount_cents': amountCents,
  };

  factory ProductExpense.fromMap(Map<String, dynamic> map) => ProductExpense(
    description: map['description'] as String? ?? '',
    amountCents: (map['amount_cents'] as num?)?.toInt() ?? 0,
  );
}

class Product {
  const Product({
    required this.id,
    required this.storeId,
    required this.name,
    this.description = '',
    this.category,
    this.imageUrl,
    this.imageUrls = const [],
    this.sku,
    this.condition = 'Usado',
    this.costCents = 0,
    this.extraCostCents = 0,
    this.expenses = const [],
    this.priceCents = 0,
    this.stockQuantity = 1,
    this.minStock = 0,
    this.status = ProductStatus.available,
    this.imei,
    this.serialNumber,
    this.brand,
    this.model,
    this.storage,
    this.ram,
    this.batteryHealth,
    this.dualSim,
    this.location,
    this.internalNotes = '',
    this.negotiation = const ProductNegotiation(),
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String storeId;
  final String name;
  final String description;
  final String? category;
  final String? imageUrl;
  final List<String> imageUrls;
  final String? sku;
  final String condition;
  final int costCents;
  final int extraCostCents;
  final List<ProductExpense> expenses;
  final int priceCents;
  final int stockQuantity;
  final int minStock;
  final ProductStatus status;
  final String? imei;
  final String? serialNumber;
  final String? brand;
  final String? model;
  final String? storage;
  final String? ram;
  final String? batteryHealth;
  final bool? dualSim;
  final String? location;
  final String internalNotes;
  final ProductNegotiation negotiation;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  int get totalCostCents => costCents + extraCostCents;
  int get profitCents => priceCents - totalCostCents;
  double get marginPercent =>
      priceCents == 0 ? 0 : (profitCents / priceCents) * 100;
  bool get isLowStock => stockQuantity <= minStock;
  bool get isOutOfStock => stockQuantity <= 0;

  Product copyWith({
    String? id,
    String? storeId,
    String? name,
    String? description,
    String? category,
    String? imageUrl,
    List<String>? imageUrls,
    String? sku,
    String? condition,
    int? costCents,
    int? extraCostCents,
    List<ProductExpense>? expenses,
    int? priceCents,
    int? stockQuantity,
    int? minStock,
    ProductStatus? status,
    String? imei,
    String? serialNumber,
    String? brand,
    String? model,
    String? storage,
    String? ram,
    String? batteryHealth,
    bool? dualSim,
    String? location,
    String? internalNotes,
    ProductNegotiation? negotiation,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Product(
      id: id ?? this.id,
      storeId: storeId ?? this.storeId,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      sku: sku ?? this.sku,
      condition: condition ?? this.condition,
      costCents: costCents ?? this.costCents,
      extraCostCents: extraCostCents ?? this.extraCostCents,
      expenses: expenses ?? this.expenses,
      priceCents: priceCents ?? this.priceCents,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      minStock: minStock ?? this.minStock,
      status: status ?? this.status,
      imei: imei ?? this.imei,
      serialNumber: serialNumber ?? this.serialNumber,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      storage: storage ?? this.storage,
      ram: ram ?? this.ram,
      batteryHealth: batteryHealth ?? this.batteryHealth,
      dualSim: dualSim ?? this.dualSim,
      location: location ?? this.location,
      internalNotes: internalNotes ?? this.internalNotes,
      negotiation: negotiation ?? this.negotiation,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'store_id': storeId,
    'name': name,
    'description': description,
    'category': category,
    'image_url': imageUrl,
    'image_urls': imageUrls,
    'sku': sku,
    'condition': condition,
    'cost_cents': costCents,
    'extra_cost_cents': extraCostCents,
    'expenses': expenses.map((e) => e.toMap()).toList(),
    'price_cents': priceCents,
    'stock_quantity': stockQuantity,
    'min_stock': minStock,
    'status': status.value,
    'imei': imei,
    'serial_number': serialNumber,
    'brand': brand,
    'model': model,
    'storage': storage,
    'ram': ram,
    'battery_health': batteryHealth,
    'dual_sim': dualSim,
    'location': location,
    'internal_notes': internalNotes,
    ...negotiation.toMap(),
  };

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'] as String,
      storeId: map['store_id'] as String,
      name: map['name'] as String? ?? '',
      description: map['description'] as String? ?? '',
      category: map['category'] as String?,
      imageUrl: map['image_url'] as String?,
      imageUrls: _stringList(map['image_urls']),
      sku: map['sku'] as String?,
      condition: map['condition'] as String? ?? 'Usado',
      costCents: (map['cost_cents'] as num?)?.toInt() ?? 0,
      extraCostCents: (map['extra_cost_cents'] as num?)?.toInt() ?? 0,
      expenses: _expenseList(map['expenses']),
      priceCents: (map['price_cents'] as num?)?.toInt() ?? 0,
      stockQuantity: (map['stock_quantity'] as num?)?.toInt() ?? 0,
      minStock: (map['min_stock'] as num?)?.toInt() ?? 0,
      status: ProductStatusX.fromValue(map['status'] as String?),
      imei: map['imei'] as String?,
      serialNumber: map['serial_number'] as String?,
      brand: map['brand'] as String?,
      model: map['model'] as String?,
      storage: map['storage'] as String?,
      ram: map['ram'] as String?,
      batteryHealth: map['battery_health'] as String?,
      dualSim: map['dual_sim'] as bool?,
      location: map['location'] as String?,
      internalNotes: map['internal_notes'] as String? ?? '',
      negotiation: ProductNegotiation.fromMap(map),
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
      updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? ''),
    );
  }

  static List<String> _stringList(dynamic value) {
    if (value is List) {
      return value.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }
    return const [];
  }

  static List<ProductExpense> _expenseList(dynamic value) {
    if (value is List) {
      return value
          .whereType<Map>()
          .map((e) => ProductExpense.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }
}
