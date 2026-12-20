import 'product_negotiation.dart';

class NegotiationTarget {
  const NegotiationTarget({
    required this.productId,
    required this.storeId,
    required this.storeName,
    this.storeSlug,
    this.storeWhatsapp,
    this.city,
    this.state,
    required this.title,
    this.description = '',
    this.category,
    this.priceCents = 0,
    this.condition = 'Usado',
    this.imageUrls = const [],
    this.brand,
    this.model,
    this.storage,
    this.ram,
    this.batteryHealth,
    this.dualSim,
    this.negotiation = const ProductNegotiation(),
    this.isMine = false,
  });

  final String productId;
  final String storeId;
  final String storeName;
  final String? storeSlug;
  final String? storeWhatsapp;
  final String? city;
  final String? state;
  final String title;
  final String description;
  final String? category;
  final int priceCents;
  final String condition;
  final List<String> imageUrls;
  final String? brand;
  final String? model;
  final String? storage;
  final String? ram;
  final String? batteryHealth;
  final bool? dualSim;
  final ProductNegotiation negotiation;
  final bool isMine;

  String? get primaryImageUrl => imageUrls.isEmpty ? null : imageUrls.first;

  factory NegotiationTarget.fromMap(Map<String, dynamic> map) {
    final images = <String>{
      if ((map['image_url'] as String?)?.trim().isNotEmpty ?? false)
        (map['image_url'] as String).trim(),
      ..._stringList(map['image_urls']),
    }.toList();
    return NegotiationTarget(
      productId: map['product_id'] as String? ?? '',
      storeId: map['store_id'] as String? ?? '',
      storeName: map['store_name'] as String? ?? 'Loja',
      storeSlug: map['store_slug'] as String?,
      storeWhatsapp: map['store_whatsapp'] as String?,
      city: map['city'] as String?,
      state: map['state'] as String?,
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      category: map['category'] as String?,
      priceCents: (map['price_cents'] as num?)?.toInt() ?? 0,
      condition: map['condition'] as String? ?? 'Usado',
      imageUrls: images,
      brand: map['brand'] as String?,
      model: map['model'] as String?,
      storage: map['storage'] as String?,
      ram: map['ram'] as String?,
      batteryHealth: map['battery_health'] as String?,
      dualSim: map['dual_sim'] as bool?,
      negotiation: ProductNegotiation.fromMap(map),
      isMine: map['is_mine'] as bool? ?? false,
    );
  }

  static List<String> _stringList(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }
}
