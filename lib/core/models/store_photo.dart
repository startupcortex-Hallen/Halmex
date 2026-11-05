class StorePhoto {
  const StorePhoto({
    required this.id,
    required this.storeId,
    required this.url,
    this.storagePath,
    this.sortOrder = 0,
  });

  final String id;
  final String storeId;
  final String url;
  final String? storagePath;
  final int sortOrder;

  factory StorePhoto.fromMap(Map<String, dynamic> map) => StorePhoto(
        id: map['id'] as String,
        storeId: map['store_id'] as String? ?? '',
        url: map['url'] as String? ?? '',
        storagePath: map['storage_path'] as String?,
        sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      );
}
