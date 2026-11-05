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
}
