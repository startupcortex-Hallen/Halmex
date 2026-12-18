class AdminOverview {
  const AdminOverview({
    this.users = 0,
    this.stores = 0,
    this.activeSubscriptions = 0,
    this.trialingSubscriptions = 0,
    this.pastDueSubscriptions = 0,
    this.canceledSubscriptions = 0,
    this.mrrCents = 0,
    this.revenue30dCents = 0,
    this.newStores30d = 0,
    this.openFiadoCents = 0,
    this.opportunities = 0,
    this.failedWebhooks = 0,
    this.aiUsed = 0,
    this.searches = 0,
  });

  final int users;
  final int stores;
  final int activeSubscriptions;
  final int trialingSubscriptions;
  final int pastDueSubscriptions;
  final int canceledSubscriptions;
  final int mrrCents;
  final int revenue30dCents;
  final int newStores30d;
  final int openFiadoCents;
  final int opportunities;
  final int failedWebhooks;
  final int aiUsed;
  final int searches;

  factory AdminOverview.fromMap(Map<String, dynamic> map) => AdminOverview(
    users: (map['users'] as num?)?.toInt() ?? 0,
    stores: (map['stores'] as num?)?.toInt() ?? 0,
    activeSubscriptions: (map['active_subscriptions'] as num?)?.toInt() ?? 0,
    trialingSubscriptions:
        (map['trialing_subscriptions'] as num?)?.toInt() ?? 0,
    pastDueSubscriptions: (map['past_due_subscriptions'] as num?)?.toInt() ?? 0,
    canceledSubscriptions:
        (map['canceled_subscriptions'] as num?)?.toInt() ?? 0,
    mrrCents: (map['mrr_cents'] as num?)?.toInt() ?? 0,
    revenue30dCents: (map['revenue_30d_cents'] as num?)?.toInt() ?? 0,
    newStores30d: (map['new_stores_30d'] as num?)?.toInt() ?? 0,
    openFiadoCents: (map['open_fiado_cents'] as num?)?.toInt() ?? 0,
    opportunities: (map['opportunities'] as num?)?.toInt() ?? 0,
    failedWebhooks: (map['failed_webhooks'] as num?)?.toInt() ?? 0,
    aiUsed: (map['ai_used'] as num?)?.toInt() ?? 0,
    searches: (map['searches'] as num?)?.toInt() ?? 0,
  );
}

class AdminUserStore {
  const AdminUserStore({
    required this.id,
    required this.name,
    this.planName,
    this.deleted = false,
  });

  final String id;
  final String name;
  final String? planName;
  final bool deleted;

  factory AdminUserStore.fromMap(Map<String, dynamic> map) => AdminUserStore(
    id: map['id'] as String,
    name: map['name'] as String? ?? '',
    planName: map['plan_name'] as String?,
    deleted: map['deleted_at'] != null,
  );
}

class AdminUser {
  const AdminUser({
    required this.id,
    required this.email,
    required this.name,
    this.phone,
    this.role = 'owner',
    this.isPlatformAdmin = false,
    this.createdAt,
    this.lastSignInAt,
    this.bannedUntil,
    this.emailConfirmedAt,
    this.stores = const [],
  });

  final String id;
  final String email;
  final String name;
  final String? phone;
  final String role;
  final bool isPlatformAdmin;
  final DateTime? createdAt;
  final DateTime? lastSignInAt;
  final DateTime? bannedUntil;
  final DateTime? emailConfirmedAt;
  final List<AdminUserStore> stores;

  bool get isBanned =>
      bannedUntil != null && bannedUntil!.isAfter(DateTime.now());

  factory AdminUser.fromMap(Map<String, dynamic> map) => AdminUser(
    id: (map['id'] ?? map['user_id']) as String? ?? '',
    email: map['email'] as String? ?? '',
    name: map['name'] as String? ?? '',
    phone: map['phone'] as String?,
    role: map['role'] as String? ?? 'owner',
    isPlatformAdmin: map['is_platform_admin'] as bool? ?? false,
    createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
    lastSignInAt: DateTime.tryParse(map['last_sign_in_at'] as String? ?? ''),
    bannedUntil: DateTime.tryParse(map['banned_until'] as String? ?? ''),
    emailConfirmedAt: DateTime.tryParse(
      map['email_confirmed_at'] as String? ?? '',
    ),
    stores: (map['stores'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((item) => AdminUserStore.fromMap(Map<String, dynamic>.from(item)))
        .toList(),
  );
}

class AdminStore {
  const AdminStore({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.slug,
    this.ownerName = '',
    this.description = '',
    this.whatsapp,
    this.phone,
    this.city,
    this.state,
    this.isPublic = false,
    this.planSlug = 'trial',
    this.planName = 'Trial',
    this.deletedAt,
    this.createdAt,
    this.owner,
    this.subscription,
  });

  final String id;
  final String ownerId;
  final String name;
  final String slug;
  final String ownerName;
  final String description;
  final String? whatsapp;
  final String? phone;
  final String? city;
  final String? state;
  final bool isPublic;
  final String planSlug;
  final String planName;
  final DateTime? deletedAt;
  final DateTime? createdAt;
  final AdminUser? owner;
  final Map<String, dynamic>? subscription;

  bool get isDeleted => deletedAt != null;

  factory AdminStore.fromMap(Map<String, dynamic> map) {
    final ownerMap = map['owner'];
    return AdminStore(
      id: map['id'] as String,
      ownerId: map['owner_id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      slug: map['slug'] as String? ?? '',
      ownerName: map['owner_name'] as String? ?? '',
      description: map['description'] as String? ?? '',
      whatsapp: map['whatsapp'] as String?,
      phone: map['phone'] as String?,
      city: map['city'] as String?,
      state: map['state'] as String?,
      isPublic: map['is_public'] as bool? ?? false,
      planSlug: map['plan_slug'] as String? ?? 'trial',
      planName: map['plan_name'] as String? ?? 'Trial',
      deletedAt: DateTime.tryParse(map['deleted_at'] as String? ?? ''),
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
      owner: ownerMap is Map
          ? AdminUser.fromMap(Map<String, dynamic>.from(ownerMap))
          : null,
      subscription: map['subscription'] is Map
          ? Map<String, dynamic>.from(map['subscription'] as Map)
          : null,
    );
  }
}

class AdminSubscription {
  const AdminSubscription({
    required this.id,
    required this.storeId,
    required this.status,
    this.planId,
    this.planName,
    this.storeName,
    this.storeSlug,
    this.currentPeriodEnd,
    this.trialEndsAt,
    this.canceledAt,
    this.provider = 'kiwify',
  });

  final String id;
  final String storeId;
  final String? planId;
  final String? planName;
  final String? storeName;
  final String? storeSlug;
  final String status;
  final DateTime? currentPeriodEnd;
  final DateTime? trialEndsAt;
  final DateTime? canceledAt;
  final String provider;

  factory AdminSubscription.fromMap(Map<String, dynamic> map) {
    final plan = map['plan'];
    final store = map['store'];
    return AdminSubscription(
      id: map['id'] as String,
      storeId: map['store_id'] as String? ?? '',
      planId: map['plan_id'] as String?,
      planName: plan is Map ? plan['name'] as String? : null,
      storeName: store is Map ? store['name'] as String? : null,
      storeSlug: store is Map ? store['slug'] as String? : null,
      status: map['status'] as String? ?? 'trialing',
      currentPeriodEnd: DateTime.tryParse(
        map['current_period_end'] as String? ?? '',
      ),
      trialEndsAt: DateTime.tryParse(map['trial_ends_at'] as String? ?? ''),
      canceledAt: DateTime.tryParse(map['canceled_at'] as String? ?? ''),
      provider: map['provider'] as String? ?? 'kiwify',
    );
  }
}

class AdminPayment {
  const AdminPayment({
    required this.id,
    this.storeId,
    this.storeName,
    this.provider = 'kiwify',
    this.providerOrderId = '',
    this.status = 'pending',
    this.amountCents = 0,
    this.paidAt,
    this.createdAt,
    this.environment = 'production',
    this.paymentMethod,
    this.externalReference,
    this.preferenceId,
    this.rawPayload = const {},
  });

  final String id;
  final String? storeId;
  final String? storeName;
  final String provider;
  final String providerOrderId;
  final String status;
  final int amountCents;
  final DateTime? paidAt;
  final DateTime? createdAt;
  final String environment;
  final String? paymentMethod;
  final String? externalReference;
  final String? preferenceId;
  final Map<String, dynamic> rawPayload;

  bool get isMercadoPago => provider == 'mercadopago';
  bool get isSandbox => environment == 'test';

  factory AdminPayment.fromMap(Map<String, dynamic> map) => AdminPayment(
    id: map['id'] as String,
    storeId: map['store_id'] as String?,
    storeName: map['store'] is Map
        ? (map['store'] as Map)['name'] as String?
        : null,
    provider: map['provider'] as String? ?? 'kiwify',
    providerOrderId: map['provider_order_id'] as String? ?? '',
    status: map['status'] as String? ?? 'pending',
    amountCents: (map['amount_cents'] as num?)?.toInt() ?? 0,
    paidAt: DateTime.tryParse(map['paid_at'] as String? ?? ''),
    createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
    environment: map['environment'] as String? ?? 'production',
    paymentMethod: map['payment_method'] as String?,
    externalReference: map['external_reference'] as String?,
    preferenceId: map['preference_id'] as String?,
    rawPayload: map['raw_payload'] is Map
        ? Map<String, dynamic>.from(map['raw_payload'] as Map)
        : const {},
  );
}

class AdminUsage {
  const AdminUsage({
    required this.id,
    required this.storeId,
    this.storeName,
    required this.feature,
    required this.used,
    required this.limitValue,
    required this.periodStart,
  });

  final String id;
  final String storeId;
  final String? storeName;
  final String feature;
  final int used;
  final int limitValue;
  final DateTime periodStart;

  factory AdminUsage.fromMap(Map<String, dynamic> map) => AdminUsage(
    id: map['id'] as String,
    storeId: map['store_id'] as String? ?? '',
    storeName: map['store'] is Map
        ? (map['store'] as Map)['name'] as String?
        : null,
    feature: map['feature'] as String? ?? '',
    used: (map['used'] as num?)?.toInt() ?? 0,
    limitValue: (map['limit_value'] as num?)?.toInt() ?? 0,
    periodStart:
        DateTime.tryParse(map['period_start'] as String? ?? '') ??
        DateTime.now(),
  );
}

class AdminAuditEntry {
  const AdminAuditEntry({
    required this.id,
    this.userId,
    this.storeId,
    required this.action,
    required this.entity,
    this.entityId,
    this.before,
    this.after,
    this.createdAt,
    this.ip,
    this.userAgent,
  });

  final String id;
  final String? userId;
  final String? storeId;
  final String action;
  final String entity;
  final String? entityId;
  final dynamic before;
  final dynamic after;
  final DateTime? createdAt;
  final String? ip;
  final String? userAgent;

  factory AdminAuditEntry.fromMap(Map<String, dynamic> map) => AdminAuditEntry(
    id: map['id'] as String,
    userId: map['user_id'] as String?,
    storeId: map['store_id'] as String?,
    action: map['action'] as String? ?? '',
    entity: map['entity'] as String? ?? '',
    entityId: map['entity_id'] as String?,
    before: map['before'],
    after: map['after'],
    createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
    ip: map['ip'] as String?,
    userAgent: map['user_agent'] as String?,
  );
}

class AdminAppSetting {
  const AdminAppSetting({
    required this.key,
    required this.value,
    this.updatedAt,
  });

  final String key;
  final Map<String, dynamic> value;
  final DateTime? updatedAt;

  factory AdminAppSetting.fromMap(Map<String, dynamic> map) => AdminAppSetting(
    key: map['key'] as String,
    value: map['value'] is Map
        ? Map<String, dynamic>.from(map['value'] as Map)
        : const {},
    updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? ''),
  );
}

class AdminWebhookEvent {
  const AdminWebhookEvent({
    required this.id,
    required this.provider,
    required this.eventId,
    this.eventType,
    this.processedAt,
    this.error,
    this.createdAt,
  });

  final String id;
  final String provider;
  final String eventId;
  final String? eventType;
  final DateTime? processedAt;
  final String? error;
  final DateTime? createdAt;

  factory AdminWebhookEvent.fromMap(Map<String, dynamic> map) =>
      AdminWebhookEvent(
        id: map['id'] as String,
        provider: map['provider'] as String? ?? '',
        eventId: map['event_id'] as String? ?? '',
        eventType: map['event_type'] as String?,
        processedAt: DateTime.tryParse(map['processed_at'] as String? ?? ''),
        error: map['error'] as String?,
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? ''),
      );
}

class AdminIntegrationStatus {
  const AdminIntegrationStatus({
    this.kiwifyConfigured = false,
    this.geminiConfigured = false,
    this.infosimplesConfigured = false,
    this.telegramConfigured = false,
    this.telegramSecretConfigured = false,
    this.kiwifyWebhookConfigured = false,
    this.mercadoPagoConfigured = false,
    this.mercadoPagoWebhookConfigured = false,
    this.mercadoPagoTestStoreConfigured = false,
    this.mercadoPagoEnvironment = 'test',
    this.apifyConfigured = false,
    this.olxConfigured = false,
    this.facebookConfigured = false,
    this.mercadoLivreConfigured = false,
    this.serpapiConfigured = false,
    this.supabaseStorage = true,
  });

  final bool kiwifyConfigured;
  final bool geminiConfigured;
  final bool infosimplesConfigured;
  final bool telegramConfigured;
  final bool telegramSecretConfigured;
  final bool kiwifyWebhookConfigured;
  final bool mercadoPagoConfigured;
  final bool mercadoPagoWebhookConfigured;
  final bool mercadoPagoTestStoreConfigured;
  final String mercadoPagoEnvironment;
  final bool apifyConfigured;
  final bool olxConfigured;
  final bool facebookConfigured;
  final bool mercadoLivreConfigured;
  final bool serpapiConfigured;
  final bool supabaseStorage;

  factory AdminIntegrationStatus.fromMap(Map<String, dynamic> map) =>
      AdminIntegrationStatus(
        kiwifyConfigured: map['kiwify_configured'] as bool? ?? false,
        geminiConfigured: map['gemini_configured'] as bool? ?? false,
        infosimplesConfigured: map['infosimples_configured'] as bool? ?? false,
        telegramConfigured: map['telegram_configured'] as bool? ?? false,
        telegramSecretConfigured:
            map['telegram_secret_configured'] as bool? ?? false,
        kiwifyWebhookConfigured:
            map['kiwiify_webhook_configured'] as bool? ?? false,
        mercadoPagoConfigured: map['mercadopago_configured'] as bool? ?? false,
        mercadoPagoWebhookConfigured:
            map['mercadopago_webhook_configured'] as bool? ?? false,
        mercadoPagoTestStoreConfigured:
            map['mercadopago_test_store_configured'] as bool? ?? false,
        mercadoPagoEnvironment: map['mercadopago_env'] as String? ?? 'test',
        apifyConfigured: map['apify_configured'] as bool? ?? false,
        olxConfigured: map['olx_configured'] as bool? ?? false,
        facebookConfigured: map['facebook_configured'] as bool? ?? false,
        mercadoLivreConfigured:
            map['mercadolivre_configured'] as bool? ?? false,
        serpapiConfigured: map['serpapi_configured'] as bool? ?? false,
        supabaseStorage: map['supabase_storage'] as bool? ?? true,
      );
}
