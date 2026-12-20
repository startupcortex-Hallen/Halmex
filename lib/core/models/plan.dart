class PlanLimits {
  const PlanLimits({
    required this.searches,
    required this.frequencyMinutes,
    required this.imeiPerMonth,
    required this.aiPerMonth,
    required this.listings,
    this.aiChatPerMonth,
    this.aiAdsPerMonth,
  });

  final int searches;
  final int frequencyMinutes;
  final int imeiPerMonth;
  final int aiPerMonth;
  final int listings;
  final int? aiChatPerMonth;
  final int? aiAdsPerMonth;

  Map<String, dynamic> toMap() => {
    'searches': searches,
    'frequency_minutes': frequencyMinutes,
    'imei_per_month': imeiPerMonth,
    'ai_per_month': aiPerMonth,
    'ai_chat_per_month': aiChatPerMonth ?? aiPerMonth,
    'ai_ads_per_month': aiAdsPerMonth ?? aiPerMonth,
    'listings': listings,
  };

  factory PlanLimits.fromMap(Map<String, dynamic> map) => PlanLimits(
    searches: (map['searches'] as num?)?.toInt() ?? 0,
    frequencyMinutes: (map['frequency_minutes'] as num?)?.toInt() ?? 60,
    imeiPerMonth: (map['imei_per_month'] as num?)?.toInt() ?? 0,
    aiPerMonth: (map['ai_per_month'] as num?)?.toInt() ?? 0,
    listings: (map['listings'] as num?)?.toInt() ?? 0,
    aiChatPerMonth: (map['ai_chat_per_month'] as num?)?.toInt(),
    aiAdsPerMonth: (map['ai_ads_per_month'] as num?)?.toInt(),
  );
}

class Plan {
  const Plan({
    required this.id,
    required this.slug,
    required this.name,
    required this.priceCents,
    required this.cycleMonths,
    required this.limits,
    this.compareAtPriceCents,
    this.description = '',
    this.checkoutUrl,
    this.checkoutProvider = 'kiwify',
    this.popular = false,
    this.active = true,
  });

  final String id;
  final String slug;
  final String name;
  final int priceCents;
  final int? compareAtPriceCents;
  final int cycleMonths;
  final PlanLimits limits;
  final String description;
  final String? checkoutUrl;
  final String checkoutProvider;
  final bool popular;
  final bool active;

  bool get usesMercadoPago => checkoutProvider == 'mercadopago';

  bool get hasLegacyCheckout =>
      checkoutProvider == 'kiwify' && (checkoutUrl?.trim().isNotEmpty ?? false);

  bool get hasDiscount =>
      compareAtPriceCents != null && compareAtPriceCents! > priceCents;

  int get savingsCents => hasDiscount ? compareAtPriceCents! - priceCents : 0;

  int get discountPercent =>
      hasDiscount ? ((savingsCents / compareAtPriceCents!) * 100).round() : 0;

  Map<String, dynamic> toMap() => {
    'id': id,
    'slug': slug,
    'name': name,
    'price_cents': priceCents,
    'compare_at_price_cents': compareAtPriceCents,
    'cycle_months': cycleMonths,
    'limits': limits.toMap(),
    'description': description,
    'checkout_url': checkoutUrl,
    'checkout_provider': checkoutProvider,
    'popular': popular,
    'active': active,
  };

  factory Plan.fromMap(Map<String, dynamic> map) => Plan(
    id: map['id'] as String,
    slug: map['slug'] as String,
    name: map['name'] as String,
    priceCents: (map['price_cents'] as num?)?.toInt() ?? 0,
    compareAtPriceCents: (map['compare_at_price_cents'] as num?)?.toInt(),
    cycleMonths: (map['cycle_months'] as num?)?.toInt() ?? 1,
    limits: PlanLimits.fromMap(
      Map<String, dynamic>.from(map['limits'] as Map? ?? const {}),
    ),
    description: map['description'] as String? ?? '',
    checkoutUrl: map['checkout_url'] as String?,
    checkoutProvider: map['checkout_provider'] as String? ?? 'kiwify',
    popular: map['popular'] as bool? ?? false,
    active: map['active'] as bool? ?? true,
  );
}

class Subscription {
  const Subscription({
    required this.id,
    required this.storeId,
    required this.planId,
    required this.status,
    required this.startedAt,
    required this.currentPeriodEnd,
    this.trialEndsAt,
    this.canceledAt,
    this.provider = 'kiwify',
    this.providerSubscriptionId,
  });

  final String id;
  final String storeId;
  final String planId;
  final String status;
  final DateTime startedAt;
  final DateTime currentPeriodEnd;
  final DateTime? trialEndsAt;
  final DateTime? canceledAt;
  final String provider;
  final String? providerSubscriptionId;

  bool get isActive =>
      (status == 'active' || status == 'trialing' || status == 'past_due') &&
      currentPeriodEnd.isAfter(DateTime.now());
  bool get isTrial => status == 'trialing' || provider == 'trial';
  bool get isTrialActive => isTrial && isActive;
  bool get isTrialExpired => isTrial && !isActive;
  bool get isCoupon =>
      provider == 'coupon' ||
      (providerSubscriptionId?.startsWith('coupon:') ?? false);
  bool get isCouponActive => isCoupon && isActive;
  bool get isCouponExpired => isCoupon && !isActive;
  bool get isCanceled => canceledAt != null || status == 'canceled';

  DateTime? get trialEnd => trialEndsAt ?? (isTrial ? currentPeriodEnd : null);

  Duration get trialRemaining {
    final end = trialEnd;
    if (end == null) return Duration.zero;
    final left = end.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  double get trialProgress {
    final end = trialEnd;
    if (end == null) return 0;
    final total = end.difference(startedAt).inSeconds;
    if (total <= 0) return 0;
    final elapsed = DateTime.now().difference(startedAt).inSeconds;
    return (elapsed / total).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'store_id': storeId,
    'plan_id': planId,
    'status': status,
    'started_at': startedAt.toIso8601String(),
    'current_period_end': currentPeriodEnd.toIso8601String(),
    'trial_ends_at': trialEndsAt?.toIso8601String(),
    'canceled_at': canceledAt?.toIso8601String(),
    'provider': provider,
    'provider_subscription_id': providerSubscriptionId,
  };

  factory Subscription.fromMap(Map<String, dynamic> map) => Subscription(
    id: map['id'] as String,
    storeId: map['store_id'] as String,
    planId: map['plan_id'] as String,
    status: map['status'] as String? ?? 'trialing',
    startedAt:
        DateTime.tryParse(map['started_at'] as String? ?? '') ?? DateTime.now(),
    currentPeriodEnd:
        DateTime.tryParse(map['current_period_end'] as String? ?? '') ??
        DateTime.now(),
    trialEndsAt: DateTime.tryParse(map['trial_ends_at'] as String? ?? ''),
    canceledAt: DateTime.tryParse(map['canceled_at'] as String? ?? ''),
    provider: map['provider'] as String? ?? 'kiwify',
    providerSubscriptionId: map['provider_subscription_id'] as String?,
  );
}

class UsageSummary {
  const UsageSummary({
    required this.feature,
    required this.used,
    required this.limit,
    required this.periodStart,
  });

  final String feature;
  final int used;
  final int limit;
  final DateTime periodStart;

  int get remaining => (limit - used).clamp(0, limit);
  double get progress => limit == 0 ? 0 : used / limit;
}
