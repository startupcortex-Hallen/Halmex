class VipSupplier {
  const VipSupplier({
    required this.id,
    required this.name,
    this.description = '',
    this.tags = '',
    this.city,
    this.state,
    this.whatsapp,
    this.linkUrl,
    this.photoUrl,
    this.sortOrder = 0,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String description;
  final String tags;
  final String? city;
  final String? state;
  final String? whatsapp;
  final String? linkUrl;
  final String? photoUrl;
  final int sortOrder;
  final bool isActive;

  List<String> get tagList => tags
      .split(RegExp(r'[,;]'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();

  String get location => [city, state]
      .whereType<String>()
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .join(' · ');

  String get whatsappDigits => (whatsapp ?? '').replaceAll(RegExp(r'[^0-9]'), '');

  String? get whatsappUrl {
    final digits = whatsappDigits;
    if (digits.isEmpty) return null;
    final number = digits.startsWith('55') ? digits : '55$digits';
    return 'https://wa.me/$number';
  }

  String? get primaryLink {
    final wa = whatsappUrl;
    if (wa != null) return wa;
    final external = linkUrl?.trim() ?? '';
    return external.isEmpty ? null : external;
  }

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((item) => item.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final value = parts.first;
      return (value.length >= 2 ? value.substring(0, 2) : value).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  factory VipSupplier.fromMap(Map<String, dynamic> map) => VipSupplier(
        id: map['id'] as String? ?? '',
        name: map['name'] as String? ?? '',
        description: map['description'] as String? ?? '',
        tags: map['tags'] as String? ?? '',
        city: map['city'] as String?,
        state: map['state'] as String?,
        whatsapp: map['whatsapp'] as String?,
        linkUrl: map['link_url'] as String?,
        photoUrl: map['photo_url'] as String?,
        sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
        isActive: map['is_active'] as bool? ?? true,
      );

  Map<String, dynamic> toMap() => {
        'name': name.trim(),
        'description': description.trim(),
        'tags': tags.trim(),
        'city': _emptyToNull(city),
        'state': _emptyToNull(state)?.toUpperCase(),
        'whatsapp': _emptyToNull(whatsapp),
        'link_url': _emptyToNull(linkUrl),
        'photo_url': _emptyToNull(photoUrl),
        'sort_order': sortOrder,
        'is_active': isActive,
      };

  VipSupplier copyWith({
    String? id,
    String? name,
    String? description,
    String? tags,
    String? city,
    String? state,
    String? whatsapp,
    String? linkUrl,
    String? photoUrl,
    int? sortOrder,
    bool? isActive,
  }) =>
      VipSupplier(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        tags: tags ?? this.tags,
        city: city ?? this.city,
        state: state ?? this.state,
        whatsapp: whatsapp ?? this.whatsapp,
        linkUrl: linkUrl ?? this.linkUrl,
        photoUrl: photoUrl ?? this.photoUrl,
        sortOrder: sortOrder ?? this.sortOrder,
        isActive: isActive ?? this.isActive,
      );

  static String? _emptyToNull(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}

class VipSupplierSettings {
  const VipSupplierSettings({
    this.title = 'Fornecedores VIP',
    this.subtitle = 'Contatos selecionados para o mercado de iPhones',
    this.groupTitle = 'Grupo VIP de iPhones',
    this.groupDescription =
        'Acesso ao grupo com ofertas e contatos selecionados. O convite pode ser alterado ou desativado pelos administradores.',
    this.groupUrl,
    this.groupPhotoUrl,
    this.priceCents = 10700,
    this.disclaimer =
        'A HALMEX reúne e organiza os contatos, mas não participa das negociações. '
        'Verifique CNPJ, reputação, nota fiscal e IMEI antes de fechar qualquer compra.',
  });

  final String title;
  final String subtitle;
  final String groupTitle;
  final String groupDescription;
  final String? groupUrl;
  final String? groupPhotoUrl;
  final int priceCents;
  final String disclaimer;

  bool get hasGroup => (groupUrl?.trim().isNotEmpty ?? false);

  factory VipSupplierSettings.fromMap(
    Map<String, dynamic> map, {
    VipSupplierSettings fallback = const VipSupplierSettings(),
  }) =>
      VipSupplierSettings(
        title: _orDefault(map['title'], fallback.title),
        subtitle: _orDefault(map['subtitle'], fallback.subtitle),
        groupTitle: _orDefault(map['group_title'], fallback.groupTitle),
        groupDescription:
            _orDefault(map['group_description'], fallback.groupDescription),
        groupUrl: _emptyToNull(map['group_url']) ?? fallback.groupUrl,
        groupPhotoUrl:
            _emptyToNull(map['group_photo_url']) ?? fallback.groupPhotoUrl,
        priceCents:
            (map['price_cents'] as num?)?.toInt() ?? fallback.priceCents,
        disclaimer: _orDefault(map['disclaimer'], fallback.disclaimer),
      );

  Map<String, dynamic> toMap() => {
        'title': title.trim(),
        'subtitle': subtitle.trim(),
        'group_title': groupTitle.trim(),
        'group_description': groupDescription.trim(),
        'group_url': _emptyToNull(groupUrl),
        'group_photo_url': _emptyToNull(groupPhotoUrl),
        'price_cents': priceCents,
        'disclaimer': disclaimer.trim(),
      };

  static String _orDefault(dynamic value, String fallback) {
    final text = value is String ? value.trim() : '';
    return text.isEmpty ? fallback : text;
  }

  static String? _emptyToNull(dynamic value) {
    final text = value is String ? value.trim() : '';
    return text.isEmpty ? null : text;
  }
}

class VipSupplierDirectory {
  const VipSupplierDirectory({
    required this.settings,
    required this.suppliers,
    this.hasAccess = true,
    this.purchaseStatus,
  });

  final VipSupplierSettings settings;
  final List<VipSupplier> suppliers;
  final bool hasAccess;
  final String? purchaseStatus;

  bool get isPurchasePending =>
      purchaseStatus == 'pending' || purchaseStatus == 'in_process';

  int get activeCount => suppliers.where((item) => item.isActive).length;

  List<String> get states => suppliers
      .map((item) => item.state?.trim().toUpperCase() ?? '')
      .where((item) => item.isNotEmpty)
      .toSet()
      .toList()
    ..sort();
}
