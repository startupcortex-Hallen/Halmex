import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../ai/local_ai.dart';
import '../offline/network_error.dart';
import '../offline/offline_sync_service.dart';
import '../errors/app_exception.dart';
import '../models/assistant_message.dart';
import '../models/dashboard_stats.dart';
import '../models/fiado.dart';
import '../models/notification_item.dart';
import '../models/plan.dart';
import '../models/product.dart';
import '../models/radar.dart';
import '../models/sale.dart';
import '../models/service_order.dart';
import '../models/store.dart';
import '../models/warranty.dart';
import 'app_repository.dart';

class SupabaseRepository implements AppRepository {
  SupabaseRepository(this._client, {OfflineSyncService? offline}) : _offline = offline;

  final SupabaseClient _client;
  final OfflineSyncService? _offline;
  static const _uuid = Uuid();
  Store? _store;
  List<Product>? _productCache;
  List<Sale>? _saleCache;

  String get _userId {
    final user = _client.auth.currentUser;
    if (user == null) throw const AppException('Sessão expirada. Entre novamente.');
    return user.id;
  }

  Future<Store> _ensureStore() async {
    if (_store != null) return _store!;
    final existing = await _client
        .from('stores')
        .select()
        .eq('owner_id', _userId)
        .isFilter('deleted_at', null)
        .limit(1)
        .maybeSingle();
    if (existing != null) {
      _store = Store.fromMap(existing);
      return _store!;
    }
    final created = await _client.rpc<Map<String, dynamic>>(
      'bootstrap_store',
      params: {
        'p_name': _client.auth.currentUser?.userMetadata?['name'] ?? 'Minha loja',
      },
    );
    _store = Store.fromMap(Map<String, dynamic>.from(created));
    return _store!;
  }

  String get _storeId => _store?.id ?? '';

  @override
  Future<Store> getStore() async => _ensureStore();

  @override
  Future<Store> updateStore(Store store) async {
    final payload = store.toMap()
      ..remove('id')
      ..remove('plan_slug')
      ..remove('plan_name');
    final updated = await _client
        .from('stores')
        .update(payload)
        .eq('id', store.id)
        .select()
        .single();
    _store = Store.fromMap(updated);
    return _store!;
  }

  @override
  Future<Store> getPublicStore(String slug) async {
    final row = await _client
        .from('stores')
        .select()
        .eq('slug', slug)
        .eq('is_public', true)
        .isFilter('deleted_at', null)
        .maybeSingle();
    if (row == null) throw const AppException('Loja não encontrada.');
    return Store.fromMap(row);
  }

  @override
  Future<List<Product>> getPublicProducts(String slug) async {
    final store = await getPublicStore(slug);
    final rows = await _client
        .from('products')
        .select()
        .eq('store_id', store.id)
        .eq('status', 'AVAILABLE')
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);
    return rows.map((e) => Product.fromMap(e)).toList();
  }

  @override
  Future<List<Product>> getProducts() async {
    try {
      await _ensureStore();
      final rows = await _client
          .from('products')
          .select()
          .eq('store_id', _storeId)
          .isFilter('deleted_at', null)
          .order('created_at', ascending: false);
      _productCache = rows.map((e) => Product.fromMap(e)).toList();
      await _offline?.cacheProducts(_productCache!);
      return List.unmodifiable(_productCache!);
    } catch (error) {
      final cached = await _offline?.cachedProducts();
      if (cached != null && cached.isNotEmpty) return cached;
      rethrow;
    }
  }

  @override
  Future<Product?> getProduct(String id) async {
    await _ensureStore();
    final row = await _client
        .from('products')
        .select()
        .eq('store_id', _storeId)
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : Product.fromMap(row);
  }

  @override
  Future<Product> saveProduct(Product product) async {
    final localProduct = product.id.isEmpty ? product.copyWith(id: _uuid.v4()) : product;
    try {
      await _ensureStore();
      final payload = localProduct.toMap()
        ..['store_id'] = _storeId
        ..['id'] = localProduct.id
        ..['updated_at'] = DateTime.now().toUtc().toIso8601String();
      final saved = await _client
          .from('products')
          .upsert(payload)
          .select()
          .single();
      _productCache = null;
      return Product.fromMap(saved);
    } catch (error) {
      if (isNetworkError(error) && _offline != null) {
        await _offline.enqueueProductSave(localProduct);
        return localProduct;
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteProduct(String id) async {
    try {
      await _ensureStore();
      await _client
          .from('products')
          .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
          .eq('store_id', _storeId)
          .eq('id', id);
      _productCache = null;
    } catch (error) {
      if (isNetworkError(error) && _offline != null) {
        await _offline.enqueueProductDelete(id);
        return;
      }
      rethrow;
    }
  }

  @override
  Future<String> uploadProductImage({
    required String productId,
    required Uint8List bytes,
    required String extension,
  }) async {
    await _ensureStore();
    final contentType = switch (extension.toLowerCase()) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
    final path = '$_storeId/products/$productId-${DateTime.now().millisecondsSinceEpoch}.$extension';
    await _client.storage.from('product-images').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return _client.storage.from('product-images').getPublicUrl(path);
  }

  @override
  Future<String> uploadStoreAsset({
    required String storeId,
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
    final path = '$storeId/$filename';
    await _client.storage.from('store-assets').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return _client.storage.from('store-assets').getPublicUrl(path);
  }

  @override
  Future<List<Sale>> getSales({DateTime? from, DateTime? to}) async {
    try {
      await _ensureStore();
      var query = _client
          .from('sales')
          .select('*, sale_items(*)')
          .eq('store_id', _storeId);
      if (from != null) query = query.gte('sold_at', from.toUtc().toIso8601String());
      if (to != null) query = query.lte('sold_at', to.toUtc().toIso8601String());
      final rows = await query.order('sold_at', ascending: false);
      _saleCache = rows.map((row) {
        final items = (row['sale_items'] as List<dynamic>? ?? [])
            .map((e) => SaleItem.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
        return Sale.fromMap(Map<String, dynamic>.from(row), items: items);
      }).toList();
      await _offline?.cacheSales(_saleCache!);
      return List.unmodifiable(_saleCache!);
    } catch (error) {
      final cached = await _offline?.cachedSales();
      if (cached != null && cached.isNotEmpty) return cached;
      rethrow;
    }
  }

  @override
  Future<Sale> saveSale(Sale sale) async {
    try {
      await _ensureStore();
      final result = await _client.rpc<Map<String, dynamic>>(
        'create_sale',
        params: {
          'p_store_id': _storeId,
          'p_customer_id': sale.customerId.isEmpty ? null : sale.customerId,
          'p_customer_name': sale.customerName,
          'p_customer_phone': sale.customerPhone,
          'p_payment_type': sale.paymentType.value,
          'p_delivery_type': sale.deliveryType,
          'p_warranty_days': sale.warrantyDays,
          'p_notes': sale.notes,
          'p_due_date': sale.dueDate?.toUtc().toIso8601String(),
          'p_installments': sale.installments,
          'p_items': sale.items
              .map((e) => {
                    'product_id': e.productId,
                    'product_name': e.productName,
                    'quantity': e.quantity,
                    'unit_price_cents': e.unitPriceCents,
                    'unit_cost_cents': e.unitCostCents,
                    'image_url': e.imageUrl,
                  })
              .toList(),
        },
      );
      _saleCache = null;
      _productCache = null;
      return Sale.fromMap(result, items: sale.items);
    } catch (error) {
      if (isNetworkError(error) && _offline != null) {
        await _offline.enqueueSale(sale);
        return sale;
      }
      rethrow;
    }
  }

  @override
  Future<List<Fiado>> getFiados() async {
    try {
      await _ensureStore();
      final rows = await _client
          .from('fiados')
          .select('*, fiado_installments(*)')
          .eq('store_id', _storeId)
          .order('created_at', ascending: false);
      final list = rows.map((row) {
        final installments = (row['fiado_installments'] as List<dynamic>? ?? [])
            .map((e) => FiadoInstallment.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList()
          ..sort((a, b) => a.number.compareTo(b.number));
        return Fiado.fromMap(Map<String, dynamic>.from(row), installments: installments);
      }).toList();
      await _offline?.cacheFiados(list);
      return list;
    } catch (error) {
      final cached = await _offline?.cachedFiados();
      if (cached != null && cached.isNotEmpty) return cached;
      rethrow;
    }
  }

  @override
  Future<Fiado> saveFiado(Fiado fiado) async {
    final local = fiado.id.isEmpty ? fiado.copyWith(id: _uuid.v4()) : fiado;
    try {
      await _ensureStore();
      final payload = local.toMap()
        ..['id'] = local.id
        ..['store_id'] = _storeId
        ..['updated_at'] = DateTime.now().toUtc().toIso8601String();
      final saved = await _client.from('fiados').upsert(payload).select().single();
      if (local.installments.isNotEmpty) {
        final rows = local.installments
            .map((e) => e.toMap()..['fiado_id'] = local.id)
            .toList();
        await _client.from('fiado_installments').upsert(rows);
      }
      return Fiado.fromMap(saved, installments: local.installments);
    } catch (error) {
      if (isNetworkError(error) && _offline != null) {
        await _offline.enqueueFiado(local);
        return local;
      }
      rethrow;
    }
  }

  @override
  Future<void> registerFiadoPayment(String fiadoId, int amountCents, {DateTime? paidAt}) async {
    try {
      await _ensureStore();
      await _client.rpc(
        'register_fiado_payment',
        params: {
          'p_store_id': _storeId,
          'p_fiado_id': fiadoId,
          'p_amount_cents': amountCents,
          'p_paid_at': (paidAt ?? DateTime.now()).toUtc().toIso8601String(),
        },
      );
    } catch (error) {
      if (isNetworkError(error) && _offline != null) {
        await _offline.enqueueFiadoPayment(fiadoId, amountCents);
        return;
      }
      rethrow;
    }
  }

  @override
  Future<List<ServiceOrder>> getServiceOrders() async {
    await _ensureStore();
    final rows = await _client
        .from('service_orders')
        .select()
        .eq('store_id', _storeId)
        .isFilter('deleted_at', null)
        .order('opened_at', ascending: false);
    return rows.map((e) => ServiceOrder.fromMap(e)).toList();
  }

  @override
  Future<ServiceOrder> saveServiceOrder(ServiceOrder order) async {
    await _ensureStore();
    final payload = order.toMap()
      ..['store_id'] = _storeId
      ..['id'] = order.id.isEmpty ? _uuid.v4() : order.id
      ..['updated_at'] = DateTime.now().toUtc().toIso8601String();
    final saved = await _client.from('service_orders').upsert(payload).select().single();
    return ServiceOrder.fromMap(saved);
  }

  @override
  Future<void> updateServiceOrderStatus(String id, ServiceOrderStatus status) async {
    await _ensureStore();
    await _client.from('service_orders').update({
      'status': status.value,
      'delivered_at': status == ServiceOrderStatus.delivered
          ? DateTime.now().toUtc().toIso8601String()
          : null,
    }).eq('store_id', _storeId).eq('id', id);
  }

  @override
  Future<List<Warranty>> getWarranties() async {
    await _ensureStore();
    final rows = await _client
        .from('warranties')
        .select()
        .eq('store_id', _storeId)
        .order('ends_at', ascending: true);
    return rows.map((e) => Warranty.fromMap(e)).toList();
  }

  @override
  Future<Warranty> saveWarranty(Warranty warranty) async {
    await _ensureStore();
    final payload = warranty.toMap()
      ..['store_id'] = _storeId
      ..['id'] = warranty.id.isEmpty ? _uuid.v4() : warranty.id
      ..['updated_at'] = DateTime.now().toUtc().toIso8601String();
    final saved = await _client.from('warranties').upsert(payload).select().single();
    return Warranty.fromMap(saved);
  }

  @override
  Future<List<RadarSearch>> getSearches() async {
    await _ensureStore();
    final rows = await _client
        .from('radar_searches')
        .select()
        .eq('store_id', _storeId)
        .order('created_at', ascending: false);
    return rows.map((e) => RadarSearch.fromMap(e)).toList();
  }

  @override
  Future<RadarSearch> saveSearch(RadarSearch search) async {
    await _ensureStore();
    final payload = search.toMap()
      ..['store_id'] = _storeId
      ..['id'] = search.id.isEmpty ? _uuid.v4() : search.id
      ..['updated_at'] = DateTime.now().toUtc().toIso8601String();
    final saved = await _client.from('radar_searches').upsert(payload).select().single();
    return RadarSearch.fromMap(saved);
  }

  @override
  Future<void> toggleSearch(String id, bool active) async {
    await _ensureStore();
    await _client.from('radar_searches').update({'active': active}).eq('store_id', _storeId).eq('id', id);
  }

  @override
  Future<void> deleteSearch(String id) async {
    await _ensureStore();
    await _client
        .from('radar_searches')
        .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
        .eq('store_id', _storeId)
        .eq('id', id);
  }

  @override
  Future<List<Opportunity>> getOpportunities({String? searchId}) async {
    await _ensureStore();
    var query = _client.from('opportunities').select().eq('store_id', _storeId);
    if (searchId != null) query = query.eq('search_id', searchId);
    final rows = await query.order('found_at', ascending: false);
    return rows.map((e) => Opportunity.fromMap(e)).toList();
  }

  @override
  Future<void> updateOpportunityStatus(String id, OpportunityStatus status) async {
    await _ensureStore();
    await _client
        .from('opportunities')
        .update({'status': status.name.toUpperCase()})
        .eq('store_id', _storeId)
        .eq('id', id);
  }

  @override
  Future<DashboardStats> getDashboard({DateTime? from, DateTime? to}) async {
    await _ensureStore();
    final result = await _client.rpc<Map<String, dynamic>>(
      'dashboard_stats',
      params: {
        'p_store_id': _storeId,
        'p_from': (from ?? DateTime(DateTime.now().year, DateTime.now().month, 1))
            .toUtc()
            .toIso8601String(),
        'p_to': (to ?? DateTime(DateTime.now().year, DateTime.now().month + 1, 0, 23, 59))
            .toUtc()
            .toIso8601String(),
      },
    );
    return DashboardStats(
      revenueCents: (result['revenue_cents'] as num?)?.toInt() ?? 0,
      investmentCents: (result['investment_cents'] as num?)?.toInt() ?? 0,
      stockValueCents: (result['stock_value_cents'] as num?)?.toInt() ?? 0,
      soldCount: (result['sold_count'] as num?)?.toInt() ?? 0,
      profitCents: (result['profit_cents'] as num?)?.toInt() ?? 0,
      goalCents: (result['goal_cents'] as num?)?.toInt() ?? 0,
      salesCount: (result['sales_count'] as num?)?.toInt() ?? 0,
      productsCount: (result['products_count'] as num?)?.toInt() ?? 0,
      openFiadoCents: (result['open_fiado_cents'] as num?)?.toInt() ?? 0,
      openServiceOrders: (result['open_service_orders'] as num?)?.toInt() ?? 0,
      activeWarranties: (result['active_warranties'] as num?)?.toInt() ?? 0,
      opportunitiesCount: (result['opportunities_count'] as num?)?.toInt() ?? 0,
      periodStart: from ?? DateTime(DateTime.now().year, DateTime.now().month, 1),
      periodEnd: to ?? DateTime(DateTime.now().year, DateTime.now().month + 1, 0, 23, 59),
    );
  }

  @override
  Future<List<ChartPoint>> getRevenueSeries({int days = 7}) async {
    await _ensureStore();
    final now = DateTime.now();
    final from = now.subtract(Duration(days: days - 1));
    final sales = await getSales(from: DateTime(from.year, from.month, from.day), to: now);
    return List.generate(days, (index) {
      final date = now.subtract(Duration(days: days - 1 - index));
      final total = sales
          .where((s) => s.soldAt.year == date.year && s.soldAt.month == date.month && s.soldAt.day == date.day)
          .fold(0, (sum, s) => sum + s.totalCents);
      return ChartPoint(label: '${date.day}', valueCents: total);
    });
  }

  @override
  Future<List<NotificationItem>> getNotifications() async {
    await _ensureStore();
    final rows = await _client
        .from('notifications')
        .select()
        .eq('store_id', _storeId)
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map((row) {
      final kind = switch (row['kind']) {
        'OPPORTUNITY' => NotificationKind.opportunity,
        'SALE' => NotificationKind.sale,
        'FIADO' => NotificationKind.fiado,
        'WARRANTY' => NotificationKind.warranty,
        'SERVICE_ORDER' => NotificationKind.serviceOrder,
        _ => NotificationKind.system,
      };
      return NotificationItem(
        id: row['id'] as String,
        title: row['title'] as String? ?? '',
        body: row['body'] as String? ?? '',
        kind: kind,
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ?? DateTime.now(),
        read: row['read_at'] != null,
        actionUrl: row['action_url'] as String?,
      );
    }).toList();
  }

  @override
  Future<void> markNotificationRead(String id) async {
    await _ensureStore();
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('store_id', _storeId)
        .eq('id', id);
  }

  @override
  Future<void> markAllNotificationsRead() async {
    await _ensureStore();
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('store_id', _storeId)
        .isFilter('read_at', null);
  }

  @override
  Future<List<Plan>> getPlans() async {
    final rows = await _client.from('plans').select().eq('active', true).order('sort_order');
    return rows.map((e) => Plan.fromMap(e)).toList();
  }

  @override
  Future<List<UsageSummary>> getUsage() async {
    await _ensureStore();
    final rows = await _client.rpc<List<dynamic>>(
      'my_usage',
      params: {'p_store_id': _storeId},
    );
    return rows.map((row) {
      final map = Map<String, dynamic>.from(row as Map);
      return UsageSummary(
        feature: map['feature'] as String? ?? '',
        used: (map['used'] as num?)?.toInt() ?? 0,
        limit: (map['limit'] as num?)?.toInt() ?? 0,
        periodStart: DateTime.tryParse(map['period_start'] as String? ?? '') ?? DateTime.now(),
      );
    }).toList();
  }

  @override
  Future<Subscription?> getSubscription() async {
    await _ensureStore();
    final row = await _client
        .from('subscriptions')
        .select()
        .eq('store_id', _storeId)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : Subscription.fromMap(row);
  }

  @override
  Future<List<AssistantMessage>> getAssistantMessages() async {
    await _ensureStore();
    final rows = await _client
        .from('ai_messages')
        .select()
        .eq('store_id', _storeId)
        .order('created_at', ascending: true)
        .limit(100);
    return rows.map((e) => AssistantMessage.fromMap(e)).toList();
  }

  @override
  Future<AssistantMessage> sendAssistantMessage(String message) async {
    await _ensureStore();
    try {
      final response = await _client.functions.invoke(
        'ai-assistant',
        body: {'store_id': _storeId, 'message': message},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      return AssistantMessage(
        id: data['id'] as String? ?? _uuid.v4(),
        role: AssistantRole.assistant,
        content: data['content'] as String? ?? LocalAi.assistantReply(message),
        createdAt: DateTime.now(),
      );
    } catch (_) {
      return AssistantMessage(
        id: _uuid.v4(),
        role: AssistantRole.assistant,
        content: LocalAi.assistantReply(message),
        createdAt: DateTime.now(),
      );
    }
  }

  @override
  Future<String> validateImei(String imei) async {
    await _ensureStore();
    try {
      final response = await _client.functions.invoke(
        'imei-validate',
        body: {'store_id': _storeId, 'imei': imei.replaceAll(RegExp(r'\D'), '')},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      return data['result'] as String? ?? LocalAi.imei(imei).result;
    } catch (_) {
      return LocalAi.imei(imei).result;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getImeiHistory() async {
    await _ensureStore();
    final rows = await _client
        .from('imei_queries')
        .select()
        .eq('store_id', _storeId)
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  @override
  Future<String> generateAdCopy({
    required String product,
    required String condition,
    required String price,
    required String platform,
    String? details,
  }) async {
    await _ensureStore();
    try {
      final response = await _client.functions.invoke(
        'ai-ad-copy',
        body: {
          'store_id': _storeId,
          'product': product,
          'condition': condition,
          'price': price,
          'platform': platform,
          'details': details,
        },
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      return data['content'] as String? ??
          LocalAi.adCopy(
            product: product,
            condition: condition,
            price: price,
            platform: platform,
            details: details,
          );
    } catch (_) {
      return LocalAi.adCopy(
        product: product,
        condition: condition,
        price: price,
        platform: platform,
        details: details,
      );
    }
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
    _store = null;
    _productCache = null;
    _saleCache = null;
  }
}
