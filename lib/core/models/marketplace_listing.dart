import 'product_negotiation.dart';

class MarketplaceListing {
  const MarketplaceListing({
    required this.id,
    required this.productId,
    required this.title,
    this.description = '',
    this.priceCents = 0,
    this.condition = 'Usado',
    this.imageUrl,
    this.imageUrls = const [],
    required this.storeId,
    required this.storeName,
    this.storeSlug,
    this.city,
    this.state,
    this.whatsapp,
    this.publishedAt,
    this.isMine = false,
    this.negotiation = const ProductNegotiation(),
  });

  final String id;
  final String productId;
  final String title;
  final String description;
  final int priceCents;
  final String condition;
  final String? imageUrl;
  final List<String> imageUrls;
  final String storeId;
  final String storeName;
  final String? storeSlug;
  final String? city;
  final String? state;
  final String? whatsapp;
  final DateTime? publishedAt;
  final bool isMine;
  final ProductNegotiation negotiation;

  List<String> get images => {
    ...imageUrls.where((url) => url.trim().isNotEmpty),
    if (imageUrl?.trim().isNotEmpty ?? false) imageUrl!.trim(),
  }.toList();

  factory MarketplaceListing.fromMap(Map<String, dynamic> map) =>
      MarketplaceListing(
        id: map['id'] as String,
        productId: map['product_id'] as String? ?? '',
        title: map['title'] as String? ?? '',
        description: map['description'] as String? ?? '',
        priceCents: (map['price_cents'] as num?)?.toInt() ?? 0,
        condition: map['condition'] as String? ?? 'Usado',
        imageUrl: map['image_url'] as String?,
        imageUrls: _stringList(map['image_urls']),
        storeId: map['store_id'] as String? ?? '',
        storeName: map['store_name'] as String? ?? 'Loja',
        storeSlug: map['store_slug'] as String?,
        city: map['city'] as String?,
        state: map['state'] as String?,
        whatsapp: map['whatsapp'] as String?,
        publishedAt: DateTime.tryParse(map['published_at'] as String? ?? ''),
        isMine: map['is_mine'] as bool? ?? false,
        negotiation: ProductNegotiation.fromMap(map),
      );

  static List<String> _stringList(dynamic value) {
    if (value is List) {
      return value.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }
    return const [];
  }
}
