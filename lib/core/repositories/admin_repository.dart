import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../errors/app_exception.dart';
import '../models/admin_models.dart';
import '../models/plan.dart';
import '../models/vip_supplier.dart';

class AdminRepository {
  AdminRepository(this._client);

  final SupabaseClient _client;

  Future<dynamic> _call(
    String action, [
    Map<String, dynamic> payload = const {},
  ]) async {
    try {
      final response = await _client.functions.invoke(
        'admin-api',
        body: {'action': action, 'payload': payload},
      );
      final map = Map<String, dynamic>.from(response.data as Map);
      if (map['error'] != null) throw AppException(map['error'].toString());
      return map['data'];
    } on FunctionException catch (error) {
      final details = error.details;
      if (details is Map && details['error'] != null) {
        throw AppException(details['error'].toString());
      }
      throw AppException(
        details?.toString() ?? 'Falha na operação administrativa.',
      );
    }
  }

  Future<AdminOverview> getOverview() async {
    final data = await _call('overview');
    return AdminOverview.fromMap(Map<String, dynamic>.from(data as Map));
  }

  Future<List<AdminUser>> listUsers() async {
    final data = await _call('users.list', {'page': 1, 'per_page': 200});
    final users = (data as Map)['users'] as List<dynamic>? ?? [];
    return users
        .map(
          (item) => AdminUser.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<Map<String, dynamic>> createUser({
    required String name,
    required String email,
    required String password,
    String role = 'owner',
    String? phone,
    bool isPlatformAdmin = false,
    String? storeName,
  }) async {
    final data = await _call('users.create', {
      'name': name,
      'email': email,
      'password': password,
      'role': role,
      'phone': phone,
      'is_platform_admin': isPlatformAdmin,
      'store_name': storeName,
    });
    return Map<String, dynamic>.from(data as Map);
  }

  Future<void> updateUser({
    required String userId,
    String? name,
    String? email,
    String? phone,
    String? password,
    String? role,
    bool? isPlatformAdmin,
    bool? banned,
  }) async {
    await _call('users.update', {
      'user_id': userId,
      if (name != null) 'name': name,
      if (email != null) 'email': email,
      if (phone != null) 'phone': phone,
      if (password != null && password.isNotEmpty) 'password': password,
      if (role != null) 'role': role,
      if (isPlatformAdmin != null) 'is_platform_admin': isPlatformAdmin,
      if (banned != null) 'banned': banned,
    });
  }

  Future<void> deleteUser(String userId) async {
    await _call('users.delete', {'user_id': userId});
  }

  Future<String?> generatePasswordLink(String email) async {
    final data = await _call('users.reset', {'email': email});
    return (data as Map)['action_link'] as String?;
  }

  Future<List<AdminStore>> listStores() async {
    final data = await _call('stores.list');
    return (data as List<dynamic>)
        .map(
          (item) => AdminStore.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<Map<String, dynamic>> getStoreDetail(String storeId) async {
    final data = await _call('stores.get', {'store_id': storeId});
    return Map<String, dynamic>.from(data as Map);
  }

  Future<AdminStore> createStore({
    required String ownerId,
    required String name,
    String? slug,
    String? whatsapp,
    String? city,
    String? state,
    bool isPublic = false,
  }) async {
    final data = await _call('stores.create', {
      'owner_id': ownerId,
      'name': name,
      'slug': slug,
      'whatsapp': whatsapp,
      'city': city,
      'state': state,
      'is_public': isPublic,
    });
    return AdminStore.fromMap(Map<String, dynamic>.from(data as Map));
  }

  Future<void> updateStore(String storeId, Map<String, dynamic> values) async {
    await _call('stores.update', {'store_id': storeId, ...values});
  }

  Future<void> deleteStore(String storeId) async {
    await _call('stores.delete', {'store_id': storeId});
  }

  Future<void> restoreStore(String storeId) async {
    await _call('stores.restore', {'store_id': storeId});
  }

  Future<void> addMember(String storeId, String userId, String role) async {
    await _call('members.add', {
      'store_id': storeId,
      'user_id': userId,
      'role': role,
    });
  }

  Future<void> updateMember(String storeId, String userId, String role) async {
    await _call('members.update', {
      'store_id': storeId,
      'user_id': userId,
      'role': role,
    });
  }

  Future<void> removeMember(String storeId, String userId) async {
    await _call('members.remove', {'store_id': storeId, 'user_id': userId});
  }

  Future<List<Plan>> listPlans() async {
    final data = await _call('plans.list');
    return (data as List<dynamic>)
        .map((item) => Plan.fromMap(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<void> savePlan({
    String? planId,
    required String name,
    required String slug,
    required int priceCents,
    int? compareAtPriceCents,
    required int cycleMonths,
    required Map<String, dynamic> limits,
    String description = '',
    String? checkoutUrl,
    String checkoutProvider = 'kiwify',
    String? kiwifyOfferId,
    bool popular = false,
    bool active = true,
    int sortOrder = 0,
  }) async {
    final payload = {
      'name': name,
      'slug': slug,
      'price_cents': priceCents,
      'compare_at_price_cents': compareAtPriceCents,
      'cycle_months': cycleMonths,
      'limits': limits,
      'description': description,
      'checkout_url': checkoutUrl,
      'checkout_provider': checkoutProvider,
      'kiwify_offer_id': kiwifyOfferId,
      'popular': popular,
      'active': active,
      'sort_order': sortOrder,
    };
    if (planId == null) {
      await _call('plans.create', payload);
    } else {
      await _call('plans.update', {'plan_id': planId, ...payload});
    }
  }

  Future<bool> deletePlan(String planId) async {
    final data = await _call('plans.delete', {'plan_id': planId});
    return (data as Map)['deactivated'] as bool? ?? false;
  }

  Future<List<AdminSubscription>> listSubscriptions() async {
    final data = await _call('subscriptions.list');
    return (data as List<dynamic>)
        .map(
          (item) =>
              AdminSubscription.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<void> createSubscription({
    required String storeId,
    required String planId,
    String status = 'active',
    DateTime? currentPeriodEnd,
  }) async {
    await _call('subscriptions.create', {
      'store_id': storeId,
      'plan_id': planId,
      'status': status,
      'current_period_end': currentPeriodEnd?.toUtc().toIso8601String(),
    });
  }

  Future<void> updateSubscription({
    required String subscriptionId,
    String? status,
    String? planId,
    DateTime? currentPeriodEnd,
  }) async {
    await _call('subscriptions.update', {
      'subscription_id': subscriptionId,
      if (status != null) 'status': status,
      if (planId != null) 'plan_id': planId,
      if (currentPeriodEnd != null)
        'current_period_end': currentPeriodEnd.toUtc().toIso8601String(),
    });
  }

  Future<List<AdminPayment>> listPayments() async {
    final data = await _call('payments.list');
    return (data as List<dynamic>)
        .map(
          (item) =>
              AdminPayment.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<void> createManualPayment({
    required String storeId,
    required int amountCents,
    String note = '',
  }) async {
    await _call('payments.create_manual', {
      'store_id': storeId,
      'amount_cents': amountCents,
      'note': note,
    });
  }

  Future<void> refundPayment(String paymentId) async {
    await _call('payments.refund', {'payment_id': paymentId});
  }

  Future<List<AdminUsage>> listUsage() async {
    final data = await _call('usage.list');
    return (data as List<dynamic>)
        .map(
          (item) => AdminUsage.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<void> adjustUsage({
    required String storeId,
    required String feature,
    required int used,
    required int limitValue,
    required String periodStart,
  }) async {
    await _call('usage.adjust', {
      'store_id': storeId,
      'feature': feature,
      'used': used,
      'limit_value': limitValue,
      'period_start': periodStart,
    });
  }

  Future<void> resetUsage({
    required String storeId,
    required String feature,
  }) async {
    await _call('usage.reset', {'store_id': storeId, 'feature': feature});
  }

  Future<List<AdminAuditEntry>> listAudit() async {
    final data = await _call('audit.list');
    return (data as List<dynamic>)
        .map(
          (item) =>
              AdminAuditEntry.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<List<AdminAppSetting>> listSettings() async {
    final data = await _call('settings.list');
    return (data as List<dynamic>)
        .map(
          (item) =>
              AdminAppSetting.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<void> upsertSetting(String key, Map<String, dynamic> value) async {
    await _call('settings.upsert', {'key': key, 'value': value});
  }

  Future<void> deleteSetting(String key) async {
    await _call('settings.delete', {'key': key});
  }

  Future<void> deleteWebhook(String eventId) async {
    await _call('webhooks.delete', {'event_id': eventId});
  }

  Future<void> deleteAuditEntry(String auditId) async {
    await _call('audit.delete', {'audit_id': auditId});
  }

  Future<void> setIntegrationSecret(String name, String value) async {
    await _call('integrations.set_secret', {'name': name, 'value': value});
  }

  Future<List<AdminWebhookEvent>> listWebhooks() async {
    final data = await _call('webhooks.list');
    return (data as List<dynamic>)
        .map(
          (item) =>
              AdminWebhookEvent.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<List<Map<String, dynamic>>> listRadar() async {
    final data = await _call('radar.list');
    return (data as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> toggleRadar(String searchId, bool active) async {
    await _call('radar.toggle', {'search_id': searchId, 'active': active});
  }

  Future<void> deleteRadar(String searchId) async {
    await _call('radar.delete', {'search_id': searchId});
  }

  Future<List<Map<String, dynamic>>> listMarketplace() async {
    final data = await _call('marketplace.list');
    return (data as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> setMarketplaceStatus(String listingId, String status) async {
    await _call('marketplace.status', {
      'listing_id': listingId,
      'status': status,
    });
  }

  Future<void> deleteMarketplaceListing(String listingId) async {
    await _call('marketplace.delete', {'listing_id': listingId});
  }

  Future<VipSupplierDirectory> getVipSupplierDirectory() async {
    final data = await _call('suppliers.list');
    final map = Map<String, dynamic>.from(data as Map);
    final settings = Map<String, dynamic>.from(
      (map['settings'] as Map?) ?? const <String, dynamic>{},
    );
    final suppliers = (map['suppliers'] as List<dynamic>? ?? [])
        .map(
          (item) => VipSupplier.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
    return VipSupplierDirectory(
      settings: VipSupplierSettings.fromMap(settings),
      suppliers: suppliers,
    );
  }

  Future<void> saveVipSupplier(VipSupplier supplier) async {
    await _call('suppliers.save', {
      if (supplier.id.isNotEmpty) 'supplier_id': supplier.id,
      ...supplier.toMap(),
    });
  }

  Future<void> deleteVipSupplier(String supplierId) async {
    await _call('suppliers.delete', {'supplier_id': supplierId});
  }

  Future<void> saveVipSupplierSettings(VipSupplierSettings settings) async {
    await _call('suppliers.settings.save', settings.toMap());
  }

  Future<String> uploadVipSupplierPhoto({
    required Uint8List bytes,
    required String filename,
  }) async {
    final extension = filename.split('.').last.toLowerCase();
    final contentType = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
    final path =
        'suppliers/${DateTime.now().millisecondsSinceEpoch}-${bytes.length}.$extension';
    await _client.storage.from('supplier-assets').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return _client.storage.from('supplier-assets').getPublicUrl(path);
  }

  Future<List<Map<String, dynamic>>> listReferrals() async {
    final data = await _call('referrals.list');
    return (data as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> createReferral({
    required String storeId,
    required String code,
    required int rewardCents,
  }) async {
    await _call('referrals.create', {
      'store_id': storeId,
      'code': code,
      'reward_cents': rewardCents,
      'status': 'PENDING',
    });
  }

  Future<void> updateReferral(
    String referralId, {
    String? status,
    int? rewardCents,
  }) async {
    await _call('referrals.update', {
      'referral_id': referralId,
      if (status != null) 'status': status,
      if (rewardCents != null) 'reward_cents': rewardCents,
    });
  }

  Future<void> deleteReferral(String referralId) async {
    await _call('referrals.delete', {'referral_id': referralId});
  }

  Future<int> sendBroadcast({
    required String title,
    required String body,
    String? storeId,
    String? planSlug,
  }) async {
    final data = await _call('notifications.broadcast', {
      'title': title,
      'body': body,
      'store_id': storeId,
      'plan_slug': planSlug,
    });
    return (data as Map)['sent'] as int? ?? 0;
  }

  Future<List<Map<String, dynamic>>> listBroadcasts() async {
    final data = await _call('notifications.history');
    return (data as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<AdminIntegrationStatus> getIntegrationStatus() async {
    final data = await _call('integrations.status');
    return AdminIntegrationStatus.fromMap(
      Map<String, dynamic>.from(data as Map),
    );
  }
}
