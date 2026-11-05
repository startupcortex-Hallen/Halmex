class AdGeneration {
  const AdGeneration({
    required this.id,
    required this.product,
    required this.platform,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String product;
  final String platform;
  final String content;
  final DateTime createdAt;

  factory AdGeneration.fromMap(Map<String, dynamic> map) => AdGeneration(
        id: map['id'] as String,
        product: map['product'] as String? ?? '',
        platform: map['platform'] as String? ?? '',
        content: map['content'] as String? ?? '',
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ?? DateTime.now(),
      );
}
