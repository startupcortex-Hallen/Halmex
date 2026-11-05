enum MarketplaceSource { olx, facebook, enjoei, all }

extension MarketplaceSourceX on MarketplaceSource {
  String get label => switch (this) {
        MarketplaceSource.olx => 'OLX',
        MarketplaceSource.facebook => 'Facebook',
        MarketplaceSource.enjoei => 'Enjoei',
        MarketplaceSource.all => 'Todas',
      };

  String get value => name.toUpperCase();

  bool get hasRealCollector => true;

  static MarketplaceSource fromValue(String? value) {
    return MarketplaceSource.values.firstWhere(
      (e) => e.value == value || e.name == value,
      orElse: () => MarketplaceSource.olx,
    );
  }
}

enum SearchMode { automatic, manual }

class RadarSearch {
  const RadarSearch({
    required this.id,
    required this.storeId,
    required this.name,
    required this.term,
    required this.source,
    required this.minPriceCents,
    required this.maxPriceCents,
    required this.state,
    required this.city,
    required this.frequencyMinutes,
    required this.active,
    required this.mode,
    this.description = '',
    this.lastRunAt,
    this.opportunitiesCount = 0,
    this.createdAt,
  });

  final String id;
  final String storeId;
  final String name;
  final String description;
  final String term;
  final MarketplaceSource source;
  final int minPriceCents;
  final int maxPriceCents;
  final String state;
  final String city;
  final int frequencyMinutes;
  final bool active;
  final SearchMode mode;
  final DateTime? lastRunAt;
  final int opportunitiesCount;
  final DateTime? createdAt;

  bool get runsAutomatically => mode == SearchMode.automatic;

  bool get canRun => source.hasRealCollector;

  RadarSearch copyWith({
    String? id,
    String? storeId,
    String? name,
    String? description,
    String? term,
    MarketplaceSource? source,
    int? minPriceCents,
    int? maxPriceCents,
    String? state,
    String? city,
    int? frequencyMinutes,
    bool? active,
    SearchMode? mode,
    DateTime? lastRunAt,
    int? opportunitiesCount,
    DateTime? createdAt,
  }) {
    return RadarSearch(
      id: id ?? this.id,
      storeId: storeId ?? this.storeId,
      name: name ?? this.name,
      description: description ?? this.description,
      term: term ?? this.term,
      source: source ?? this.source,
      minPriceCents: minPriceCents ?? this.minPriceCents,
      maxPriceCents: maxPriceCents ?? this.maxPriceCents,
      state: state ?? this.state,
      city: city ?? this.city,
      frequencyMinutes: frequencyMinutes ?? this.frequencyMinutes,
      active: active ?? this.active,
      mode: mode ?? this.mode,
      lastRunAt: lastRunAt ?? this.lastRunAt,
      opportunitiesCount: opportunitiesCount ?? this.opportunitiesCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'store_id': storeId,
        'name': name,
        'description': description,
        'term': term,
        'source': source.value,
        'min_price_cents': minPriceCents,
        'max_price_cents': maxPriceCents,
        'state': state,
        'city': city,
        'frequency_minutes': frequencyMinutes,
        'active': active,
        'mode': mode.name.toUpperCase(),
        'last_run_at': lastRunAt?.toIso8601String(),
      };

  factory RadarSearch.fromMap(Map<String, dynamic> map) => RadarSearch(
        id: map['id'] as String,
        storeId: map['store_id'] as String,
        name: map['name'] as String? ?? '',
        description: map['description'] as String? ?? '',
        term: map['term'] as String? ?? '',
        source: MarketplaceSourceX.fromValue(map['source'] as String?),
        minPriceCents: (map['min_price_cents'] as num?)?.toInt() ?? 0,
        maxPriceCents: (map['max_price_cents'] as num?)?.toInt() ?? 0,
        state: map['state'] as String? ?? '',
        city: map['city'] as String? ?? '',
        frequencyMinutes: (map['frequency_minutes'] as num?)?.toInt() ?? 60,
        active: map['active'] as bool? ?? true,
        mode: (map['mode'] as String?) == 'MANUAL' ? SearchMode.manual : SearchMode.automatic,
        lastRunAt: DateTime.tryParse(map['last_run_at'] as String? ?? ''),
        opportunitiesCount: (map['opportunities_count'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
      );
}

enum OpportunityStatus { newItem, saved, discarded, contacted }

class Opportunity {
  const Opportunity({
    required this.id,
    required this.searchId,
    required this.storeId,
    required this.source,
    required this.externalId,
    required this.title,
    required this.priceCents,
    required this.averagePriceCents,
    required this.location,
    required this.url,
    required this.foundAt,
    this.description = '',
    this.imageUrl,
    this.status = OpportunityStatus.newItem,
  });

  final String id;
  final String searchId;
  final String storeId;
  final MarketplaceSource source;
  final String externalId;
  final String title;
  final String description;
  final int priceCents;
  final int averagePriceCents;
  final String location;
  final String url;
  final String? imageUrl;
  final DateTime foundAt;
  final OpportunityStatus status;

  double get discountPercent {
    if (averagePriceCents <= 0) return 0;
    return ((averagePriceCents - priceCents) / averagePriceCents) * 100;
  }

  int get savingsCents => (averagePriceCents - priceCents).clamp(0, averagePriceCents);

  Opportunity copyWith({OpportunityStatus? status}) => Opportunity(
        id: id,
        searchId: searchId,
        storeId: storeId,
        source: source,
        externalId: externalId,
        title: title,
        description: description,
        priceCents: priceCents,
        averagePriceCents: averagePriceCents,
        location: location,
        url: url,
        imageUrl: imageUrl,
        foundAt: foundAt,
        status: status ?? this.status,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'search_id': searchId,
        'store_id': storeId,
        'source': source.value,
        'external_id': externalId,
        'title': title,
        'description': description,
        'price_cents': priceCents,
        'average_price_cents': averagePriceCents,
        'location': location,
        'url': url,
        'image_url': imageUrl,
        'found_at': foundAt.toIso8601String(),
        'status': status.name.toUpperCase(),
      };

  factory Opportunity.fromMap(Map<String, dynamic> map) => Opportunity(
        id: map['id'] as String,
        searchId: map['search_id'] as String? ?? '',
        storeId: map['store_id'] as String? ?? '',
        source: MarketplaceSourceX.fromValue(map['source'] as String?),
        externalId: map['external_id'] as String? ?? '',
        title: map['title'] as String? ?? '',
        description: map['description'] as String? ?? '',
        priceCents: (map['price_cents'] as num?)?.toInt() ?? 0,
        averagePriceCents: (map['average_price_cents'] as num?)?.toInt() ?? 0,
        location: map['location'] as String? ?? '',
        url: map['url'] as String? ?? '',
        imageUrl: map['image_url'] as String?,
        foundAt: DateTime.tryParse(map['found_at'] as String? ?? '') ?? DateTime.now(),
        status: OpportunityStatus.values.firstWhere(
          (e) => e.name.toUpperCase() == map['status'],
          orElse: () => OpportunityStatus.newItem,
        ),
      );
}
