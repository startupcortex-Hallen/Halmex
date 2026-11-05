class Customer {
  const Customer({
    required this.id,
    required this.storeId,
    required this.name,
    this.phone,
    this.email,
    this.document,
    this.address,
    this.notes,
    this.createdAt,
  });

  final String id;
  final String storeId;
  final String name;
  final String? phone;
  final String? email;
  final String? document;
  final String? address;
  final String? notes;
  final DateTime? createdAt;

  Customer copyWith({
    String? id,
    String? storeId,
    String? name,
    String? phone,
    String? email,
    String? document,
    String? address,
    String? notes,
    DateTime? createdAt,
  }) {
    return Customer(
      id: id ?? this.id,
      storeId: storeId ?? this.storeId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      document: document ?? this.document,
      address: address ?? this.address,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'store_id': storeId,
        'name': name,
        'phone': phone,
        'email': email,
        'document': document,
        'address': address,
        'notes': notes,
      };

  factory Customer.fromMap(Map<String, dynamic> map) => Customer(
        id: map['id'] as String,
        storeId: map['store_id'] as String,
        name: map['name'] as String? ?? '',
        phone: map['phone'] as String?,
        email: map['email'] as String?,
        document: map['document'] as String?,
        address: map['address'] as String?,
        notes: map['notes'] as String?,
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
      );
}
