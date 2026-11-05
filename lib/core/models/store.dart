class Store {
  const Store({
    required this.id,
    required this.name,
    required this.slug,
    this.ownerName = '',
    this.logoUrl,
    this.coverUrl,
    this.description = '',
    this.storeTitle = '',
    this.bio = '',
    this.whatsapp,
    this.phone,
    this.city,
    this.state,
    this.zipCode,
    this.street,
    this.addressNumber,
    this.addressComplement,
    this.neighborhood,
    this.isPublic = false,
    this.primaryColor = '#2bcc7c',
    this.storefrontTheme = 'dark',
    this.ctaColorPreset = 'briquepro',
    this.syncProducts = true,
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
  final String storeTitle;
  final String bio;
  final String? whatsapp;
  final String? phone;
  final String? city;
  final String? state;
  final String? zipCode;
  final String? street;
  final String? addressNumber;
  final String? addressComplement;
  final String? neighborhood;
  final bool isPublic;
  final String primaryColor;
  final String storefrontTheme;
  final String ctaColorPreset;
  final bool syncProducts;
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
    String? storeTitle,
    String? bio,
    String? whatsapp,
    String? phone,
    String? city,
    String? state,
    String? zipCode,
    String? street,
    String? addressNumber,
    String? addressComplement,
    String? neighborhood,
    bool? isPublic,
    String? primaryColor,
    String? storefrontTheme,
    String? ctaColorPreset,
    bool? syncProducts,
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
      storeTitle: storeTitle ?? this.storeTitle,
      bio: bio ?? this.bio,
      whatsapp: whatsapp ?? this.whatsapp,
      phone: phone ?? this.phone,
      city: city ?? this.city,
      state: state ?? this.state,
      zipCode: zipCode ?? this.zipCode,
      street: street ?? this.street,
      addressNumber: addressNumber ?? this.addressNumber,
      addressComplement: addressComplement ?? this.addressComplement,
      neighborhood: neighborhood ?? this.neighborhood,
      isPublic: isPublic ?? this.isPublic,
      primaryColor: primaryColor ?? this.primaryColor,
      storefrontTheme: storefrontTheme ?? this.storefrontTheme,
      ctaColorPreset: ctaColorPreset ?? this.ctaColorPreset,
      syncProducts: syncProducts ?? this.syncProducts,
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
        'store_title': storeTitle,
        'bio': bio,
        'whatsapp': whatsapp,
        'phone': phone,
        'city': city,
        'state': state,
        'zip_code': zipCode,
        'street': street,
        'address_number': addressNumber,
        'address_complement': addressComplement,
        'neighborhood': neighborhood,
        'is_public': isPublic,
        'primary_color': primaryColor,
        'storefront_theme': storefrontTheme,
        'cta_color_preset': ctaColorPreset,
        'sync_products': syncProducts,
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
        storeTitle: map['store_title'] as String? ?? '',
        bio: map['bio'] as String? ?? '',
        whatsapp: map['whatsapp'] as String?,
        phone: map['phone'] as String?,
        city: map['city'] as String?,
        state: map['state'] as String?,
        zipCode: map['zip_code'] as String?,
        street: map['street'] as String?,
        addressNumber: map['address_number'] as String?,
        addressComplement: map['address_complement'] as String?,
        neighborhood: map['neighborhood'] as String?,
        isPublic: map['is_public'] as bool? ?? false,
        primaryColor: map['primary_color'] as String? ?? '#2bcc7c',
        storefrontTheme: map['storefront_theme'] as String? ?? 'dark',
        ctaColorPreset: map['cta_color_preset'] as String? ?? 'briquepro',
        syncProducts: map['sync_products'] as bool? ?? true,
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
