class Coupon {
  const Coupon({
    required this.id,
    required this.campaignName,
    required this.code,
    required this.durationDays,
    required this.validFrom,
    required this.validUntil,
    required this.maxRedemptions,
    required this.redemptionsCount,
    required this.description,
    required this.status,
    required this.effectiveStatus,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.activeGrants = 0,
    this.expiredGrants = 0,
    this.convertedCount = 0,
  });

  final String id;
  final String campaignName;
  final String code;
  final int durationDays;
  final DateTime validFrom;
  final DateTime validUntil;
  final int maxRedemptions;
  final int redemptionsCount;
  final String description;
  final String status;
  final String effectiveStatus;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int activeGrants;
  final int expiredGrants;
  final int convertedCount;

  int get remainingRedemptions =>
      (maxRedemptions - redemptionsCount).clamp(0, maxRedemptions);

  double get usageProgress =>
      maxRedemptions <= 0 ? 0 : (redemptionsCount / maxRedemptions).clamp(0, 1);

  bool get isEffectivelyActive => effectiveStatus == 'active';

  bool get canEditCode => redemptionsCount == 0;

  String get statusLabel => switch (effectiveStatus) {
    'active' => 'Ativo',
    'paused' => 'Pausado',
    'expired' => 'Expirado',
    'canceled' => 'Cancelado',
    _ => effectiveStatus,
  };

  static DateTime? _date(dynamic value) =>
      value is String ? DateTime.tryParse(value) : null;

  factory Coupon.fromMap(Map<String, dynamic> map) {
    final status = map['status'] as String? ?? 'active';
    final validUntil = _date(map['valid_until']) ?? DateTime.now();
    final effective =
        map['effective_status'] as String? ??
        (status == 'active' && validUntil.isBefore(DateTime.now())
            ? 'expired'
            : status);
    return Coupon(
      id: map['id'] as String? ?? '',
      campaignName: map['campaign_name'] as String? ?? '',
      code: map['code'] as String? ?? '',
      durationDays: (map['duration_days'] as num?)?.toInt() ?? 0,
      validFrom: _date(map['valid_from']) ?? DateTime.now(),
      validUntil: validUntil,
      maxRedemptions: (map['max_redemptions'] as num?)?.toInt() ?? 0,
      redemptionsCount: (map['redemptions_count'] as num?)?.toInt() ?? 0,
      description: map['description'] as String? ?? '',
      status: status,
      effectiveStatus: effective,
      createdBy: map['created_by'] as String?,
      createdAt: _date(map['created_at']),
      updatedAt: _date(map['updated_at']),
      activeGrants:
          (map['active_grants'] as num?)?.toInt() ??
          (map['active_accesses'] as num?)?.toInt() ??
          0,
      expiredGrants:
          (map['expired_grants'] as num?)?.toInt() ??
          (map['expired_accesses'] as num?)?.toInt() ??
          0,
      convertedCount:
          (map['converted_count'] as num?)?.toInt() ??
          (map['paid_conversions'] as num?)?.toInt() ??
          0,
    );
  }
}

class CouponPrecheck {
  const CouponPrecheck({
    required this.valid,
    required this.message,
    this.reason,
    this.code,
    this.campaignName,
    this.durationDays,
    this.validFrom,
    this.validUntil,
    this.remainingRedemptions,
    this.emailAvailable = true,
  });

  final bool valid;
  final String message;
  final String? reason;
  final String? code;
  final String? campaignName;
  final int? durationDays;
  final DateTime? validFrom;
  final DateTime? validUntil;
  final int? remainingRedemptions;
  final bool emailAvailable;

  factory CouponPrecheck.fromMap(Map<String, dynamic> map) => CouponPrecheck(
    valid: map['valid'] == true,
    message: map['message'] as String? ?? 'Não foi possível validar o cupom.',
    reason: map['reason'] as String?,
    code: map['code'] as String?,
    campaignName: map['campaign_name'] as String?,
    durationDays: (map['duration_days'] as num?)?.toInt(),
    validFrom: Coupon._date(map['valid_from']),
    validUntil: Coupon._date(map['valid_until']),
    remainingRedemptions: (map['remaining_redemptions'] as num?)?.toInt(),
    emailAvailable: map['email_available'] is bool
        ? map['email_available'] as bool
        : true,
  );
}

class CouponRedeemResult {
  const CouponRedeemResult({
    required this.ok,
    this.redemptionId,
    this.storeId,
    this.subscriptionId,
    this.planSlug,
    this.planName,
    this.couponCode,
    this.campaignName,
    this.durationDays,
    this.accessStartedAt,
    this.accessExpiresAt,
    this.redemptionsCount,
    this.remainingRedemptions,
  });

  final bool ok;
  final String? redemptionId;
  final String? storeId;
  final String? subscriptionId;
  final String? planSlug;
  final String? planName;
  final String? couponCode;
  final String? campaignName;
  final int? durationDays;
  final DateTime? accessStartedAt;
  final DateTime? accessExpiresAt;
  final int? redemptionsCount;
  final int? remainingRedemptions;

  factory CouponRedeemResult.fromMap(Map<String, dynamic> map) =>
      CouponRedeemResult(
        ok: map['ok'] == true,
        redemptionId: map['redemption_id'] as String?,
        storeId: map['store_id'] as String?,
        subscriptionId: map['subscription_id'] as String?,
        planSlug: map['plan_slug'] as String?,
        planName: map['plan_name'] as String?,
        couponCode: map['coupon_code'] as String?,
        campaignName: map['campaign_name'] as String?,
        durationDays: (map['duration_days'] as num?)?.toInt(),
        accessStartedAt: Coupon._date(map['access_started_at']),
        accessExpiresAt: Coupon._date(map['access_expires_at']),
        redemptionsCount: (map['redemptions_count'] as num?)?.toInt(),
        remainingRedemptions: (map['remaining_redemptions'] as num?)?.toInt(),
      );
}

class CouponRedemption {
  const CouponRedemption({
    required this.id,
    required this.couponId,
    required this.couponCode,
    required this.campaignName,
    required this.userId,
    required this.email,
    required this.redeemedAt,
    required this.accessStartedAt,
    required this.accessExpiresAt,
    required this.durationDays,
    required this.status,
    this.storeId,
    this.storeName = '',
    this.convertedToPaid = false,
    this.hasActivePaid = false,
  });

  final String id;
  final String couponId;
  final String couponCode;
  final String campaignName;
  final String userId;
  final String email;
  final String? storeId;
  final String storeName;
  final DateTime redeemedAt;
  final DateTime accessStartedAt;
  final DateTime accessExpiresAt;
  final int durationDays;
  final String status;
  final bool convertedToPaid;
  final bool hasActivePaid;

  bool get isActive => status == 'active';

  String get statusLabel => switch (status) {
    'active' => 'Ativo',
    'expired' => 'Expirado',
    'revoked' => 'Revogado',
    _ => status,
  };

  factory CouponRedemption.fromMap(
    Map<String, dynamic> map,
  ) => CouponRedemption(
    id: map['id'] as String? ?? '',
    couponId: map['coupon_id'] as String? ?? '',
    couponCode: map['coupon_code'] as String? ?? '',
    campaignName: map['campaign_name'] as String? ?? '',
    userId: map['user_id'] as String? ?? '',
    email: map['email'] as String? ?? '',
    storeId: map['store_id'] as String?,
    storeName: map['store_name'] as String? ?? '',
    redeemedAt: Coupon._date(map['redeemed_at']) ?? DateTime.now(),
    accessStartedAt: Coupon._date(map['access_started_at']) ?? DateTime.now(),
    accessExpiresAt: Coupon._date(map['access_expires_at']) ?? DateTime.now(),
    durationDays: (map['duration_days'] as num?)?.toInt() ?? 0,
    status: map['status'] as String? ?? 'active',
    convertedToPaid: map['converted_to_paid'] == true,
    hasActivePaid: map['has_active_paid'] == true,
  );
}

class CouponCampaignStats {
  const CouponCampaignStats({
    required this.couponId,
    required this.campaignName,
    required this.code,
    required this.effectiveStatus,
    required this.redemptions,
    required this.maxRedemptions,
    required this.activeAccesses,
    required this.expiredAccesses,
    required this.paidConversions,
    required this.stillUsing,
  });

  final String couponId;
  final String campaignName;
  final String code;
  final String effectiveStatus;
  final int redemptions;
  final int maxRedemptions;
  final int activeAccesses;
  final int expiredAccesses;
  final int paidConversions;
  final int stillUsing;

  factory CouponCampaignStats.fromMap(Map<String, dynamic> map) =>
      CouponCampaignStats(
        couponId: map['coupon_id'] as String? ?? '',
        campaignName: map['campaign_name'] as String? ?? '',
        code: map['code'] as String? ?? '',
        effectiveStatus: map['effective_status'] as String? ?? 'active',
        redemptions: (map['redemptions'] as num?)?.toInt() ?? 0,
        maxRedemptions: (map['max_redemptions'] as num?)?.toInt() ?? 0,
        activeAccesses: (map['active_accesses'] as num?)?.toInt() ?? 0,
        expiredAccesses: (map['expired_accesses'] as num?)?.toInt() ?? 0,
        paidConversions: (map['paid_conversions'] as num?)?.toInt() ?? 0,
        stillUsing: (map['still_using'] as num?)?.toInt() ?? 0,
      );
}

class CouponStats {
  const CouponStats({
    this.totalCoupons = 0,
    this.activeCoupons = 0,
    this.totalRedemptions = 0,
    this.totalPeople = 0,
    this.activeAccesses = 0,
    this.expiredAccesses = 0,
    this.paidConversions = 0,
    this.stillUsing = 0,
    this.campaigns = const [],
  });

  final int totalCoupons;
  final int activeCoupons;
  final int totalRedemptions;
  final int totalPeople;
  final int activeAccesses;
  final int expiredAccesses;
  final int paidConversions;
  final int stillUsing;
  final List<CouponCampaignStats> campaigns;

  factory CouponStats.fromMap(Map<String, dynamic> map) => CouponStats(
    totalCoupons: (map['total_coupons'] as num?)?.toInt() ?? 0,
    activeCoupons: (map['active_coupons'] as num?)?.toInt() ?? 0,
    totalRedemptions: (map['total_redemptions'] as num?)?.toInt() ?? 0,
    totalPeople: (map['total_people'] as num?)?.toInt() ?? 0,
    activeAccesses: (map['active_accesses'] as num?)?.toInt() ?? 0,
    expiredAccesses: (map['expired_accesses'] as num?)?.toInt() ?? 0,
    paidConversions: (map['paid_conversions'] as num?)?.toInt() ?? 0,
    stillUsing: (map['still_using'] as num?)?.toInt() ?? 0,
    campaigns: (map['campaigns'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map(
          (item) =>
              CouponCampaignStats.fromMap(Map<String, dynamic>.from(item)),
        )
        .toList(),
  );
}
