class Store {
  const Store({
    required this.id,
    required this.name,
    required this.slug,
    this.ownerName = '',
    this.logoUrl,
    this.coverUrl,
    this.description = '',
    this.whatsapp,
    this.phone,
    this.city,
    this.state,
    this.isPublic = false,
    this.primaryColor = '#2bcc7c',
    this.bankName,
    this.pixKeyType = 'CPF',
    this.pixKey,
    this.pixReceiverName,
    this.pixReceiverCity,
    this.documentEmitterName,
    this.documentEmitterDocument,
    this.planSlug = 'trial',
    this.planName = 'Trial',
  });

  final String id;
  final String name;
  final String slug;
  final String ownerName;
  final String? logoUrl;
  final String? coverUrl;
  final String description;
  final String? whatsapp;
  final String? phone;
  final String? city;
  final String? state;
  final bool isPublic;
  final String primaryColor;
  final String? bankName;
  final String pixKeyType;
  final String? pixKey;
  final String? pixReceiverName;
  final String? pixReceiverCity;
  final String? documentEmitterName;
  final String? documentEmitterDocument;
  final String planSlug;
  final String planName;

  Store copyWith({
    String? id,
    String? name,
    String? slug,
    String? ownerName,
    String? logoUrl,
    String? coverUrl,
    String? description,
    String? whatsapp,
    String? phone,
    String? city,
    String? state,
    bool? isPublic,
    String? primaryColor,
    String? bankName,
    String? pixKeyType,
    String? pixKey,
    String? pixReceiverName,
    String? pixReceiverCity,
    String? documentEmitterName,
    String? documentEmitterDocument,
    String? planSlug,
    String? planName,
  }) {
    return Store(
      id: id ?? this.id,
      name: name ?? this.name,
      slug: slug ?? this.slug,
      ownerName: ownerName ?? this.ownerName,
      logoUrl: logoUrl ?? this.logoUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      description: description ?? this.description,
      whatsapp: whatsapp ?? this.whatsapp,
      phone: phone ?? this.phone,
      city: city ?? this.city,
      state: state ?? this.state,
      isPublic: isPublic ?? this.isPublic,
      primaryColor: primaryColor ?? this.primaryColor,
      bankName: bankName ?? this.bankName,
      pixKeyType: pixKeyType ?? this.pixKeyType,
      pixKey: pixKey ?? this.pixKey,
      pixReceiverName: pixReceiverName ?? this.pixReceiverName,
      pixReceiverCity: pixReceiverCity ?? this.pixReceiverCity,
      documentEmitterName: documentEmitterName ?? this.documentEmitterName,
      documentEmitterDocument: documentEmitterDocument ?? this.documentEmitterDocument,
      planSlug: planSlug ?? this.planSlug,
      planName: planName ?? this.planName,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'slug': slug,
        'owner_name': ownerName,
        'logo_url': logoUrl,
        'cover_url': coverUrl,
        'description': description,
        'whatsapp': whatsapp,
        'phone': phone,
        'city': city,
        'state': state,
        'is_public': isPublic,
        'primary_color': primaryColor,
        'bank_name': bankName,
        'pix_key_type': pixKeyType,
        'pix_key': pixKey,
        'pix_receiver_name': pixReceiverName,
        'pix_receiver_city': pixReceiverCity,
        'document_emitter_name': documentEmitterName,
        'document_emitter_document': documentEmitterDocument,
      };

  factory Store.fromMap(Map<String, dynamic> map) => Store(
        id: map['id'] as String,
        name: map['name'] as String? ?? '',
        slug: map['slug'] as String? ?? '',
        ownerName: map['owner_name'] as String? ?? '',
        logoUrl: map['logo_url'] as String?,
        coverUrl: map['cover_url'] as String?,
        description: map['description'] as String? ?? '',
        whatsapp: map['whatsapp'] as String?,
        phone: map['phone'] as String?,
        city: map['city'] as String?,
        state: map['state'] as String?,
        isPublic: map['is_public'] as bool? ?? false,
        primaryColor: map['primary_color'] as String? ?? '#2bcc7c',
        bankName: map['bank_name'] as String?,
        pixKeyType: map['pix_key_type'] as String? ?? 'CPF',
        pixKey: map['pix_key'] as String?,
        pixReceiverName: map['pix_receiver_name'] as String?,
        pixReceiverCity: map['pix_receiver_city'] as String?,
        documentEmitterName: map['document_emitter_name'] as String?,
        documentEmitterDocument: map['document_emitter_document'] as String?,
        planSlug: map['plan_slug'] as String? ?? 'trial',
        planName: map['plan_name'] as String? ?? 'Trial',
      );
}
