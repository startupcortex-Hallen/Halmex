class MarketplaceListing {
  const MarketplaceListing({
    required this.id,
    required this.productId,
    required this.title,
    this.description = '',
    this.priceCents = 0,
    this.condition = 'Usado',
    this.imageUrl,
    required this.storeId,
    required this.storeName,
    this.storeSlug,
    this.city,
    this.state,
    this.whatsapp,
    this.publishedAt,
    this.isMine = false,
  });

  final String id;
  final String productId;
  final String title;
  final String description;
  final int priceCents;
  final String condition;
  final String? imageUrl;
  final String storeId;
  final String storeName;
  final String? storeSlug;
  final String? city;
  final String? state;
  final String? whatsapp;
  final DateTime? publishedAt;
  final bool isMine;

  factory MarketplaceListing.fromMap(Map<String, dynamic> map) => MarketplaceListing(
        id: map['id'] as String,
        productId: map['product_id'] as String? ?? '',
        title: map['title'] as String? ?? '',
        description: map['description'] as String? ?? '',
        priceCents: (map['price_cents'] as num?)?.toInt() ?? 0,
        condition: map['condition'] as String? ?? 'Usado',
        imageUrl: map['image_url'] as String?,
        storeId: map['store_id'] as String? ?? '',
        storeName: map['store_name'] as String? ?? 'Loja',
        storeSlug: map['store_slug'] as String?,
        city: map['city'] as String?,
        state: map['state'] as String?,
        whatsapp: map['whatsapp'] as String?,
        publishedAt: DateTime.tryParse(map['published_at'] as String? ?? ''),
        isMine: map['is_mine'] as bool? ?? false,
      );
}
