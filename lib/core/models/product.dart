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

class Product {
  const Product({
    required this.id,
    required this.storeId,
    required this.name,
    this.description = '',
    this.category,
    this.imageUrl,
    this.sku,
    this.condition = 'Usado',
    this.costCents = 0,
    this.priceCents = 0,
    this.stockQuantity = 1,
    this.minStock = 0,
    this.status = ProductStatus.available,
    this.imei,
    this.serialNumber,
    this.brand,
    this.model,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String storeId;
  final String name;
  final String description;
  final String? category;
  final String? imageUrl;
  final String? sku;
  final String condition;
  final int costCents;
  final int priceCents;
  final int stockQuantity;
  final int minStock;
  final ProductStatus status;
  final String? imei;
  final String? serialNumber;
  final String? brand;
  final String? model;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  int get profitCents => priceCents - costCents;
  double get marginPercent => priceCents == 0 ? 0 : (profitCents / priceCents) * 100;
  bool get isLowStock => stockQuantity <= minStock;
  bool get isOutOfStock => stockQuantity <= 0;

  Product copyWith({
    String? id,
    String? storeId,
    String? name,
    String? description,
    String? category,
    String? imageUrl,
    String? sku,
    String? condition,
    int? costCents,
    int? priceCents,
    int? stockQuantity,
    int? minStock,
    ProductStatus? status,
    String? imei,
    String? serialNumber,
    String? brand,
    String? model,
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
      sku: sku ?? this.sku,
      condition: condition ?? this.condition,
      costCents: costCents ?? this.costCents,
      priceCents: priceCents ?? this.priceCents,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      minStock: minStock ?? this.minStock,
      status: status ?? this.status,
      imei: imei ?? this.imei,
      serialNumber: serialNumber ?? this.serialNumber,
      brand: brand ?? this.brand,
      model: model ?? this.model,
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
        'sku': sku,
        'condition': condition,
        'cost_cents': costCents,
        'price_cents': priceCents,
        'stock_quantity': stockQuantity,
        'min_stock': minStock,
        'status': status.value,
        'imei': imei,
        'serial_number': serialNumber,
        'brand': brand,
        'model': model,
      };

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'] as String,
      storeId: map['store_id'] as String,
      name: map['name'] as String? ?? '',
      description: map['description'] as String? ?? '',
      category: map['category'] as String?,
      imageUrl: map['image_url'] as String?,
      sku: map['sku'] as String?,
      condition: map['condition'] as String? ?? 'Usado',
      costCents: (map['cost_cents'] as num?)?.toInt() ?? 0,
      priceCents: (map['price_cents'] as num?)?.toInt() ?? 0,
      stockQuantity: (map['stock_quantity'] as num?)?.toInt() ?? 0,
      minStock: (map['min_stock'] as num?)?.toInt() ?? 0,
      status: ProductStatusX.fromValue(map['status'] as String?),
      imei: map['imei'] as String?,
      serialNumber: map['serial_number'] as String?,
      brand: map['brand'] as String?,
      model: map['model'] as String?,
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
      updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? ''),
    );
  }
}
