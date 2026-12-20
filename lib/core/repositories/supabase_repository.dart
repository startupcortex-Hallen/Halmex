import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../ai/local_ai.dart';
import '../offline/network_error.dart';
import '../offline/offline_sync_service.dart';
import '../errors/app_exception.dart';
import '../models/ad_generation.dart';
import '../models/assistant_message.dart';
import '../models/dashboard_stats.dart';
import '../models/fiado.dart';
import '../models/imei_validation.dart';
import '../models/marketplace_listing.dart';
import '../models/negotiation_target.dart';
import '../models/notification_item.dart';
import '../models/plan.dart';
import '../models/product.dart';
import '../models/product_negotiation.dart';
import '../models/product_proposal.dart';
import '../models/radar.dart';
import '../models/sale.dart';
import '../models/service_order.dart';
import '../models/store.dart';
import '../models/store_photo.dart';
import '../models/vip_supplier.dart';
import '../models/warranty.dart';
import 'app_repository.dart';

class SupabaseRepository implements AppRepository {
  SupabaseRepository(this._client, {OfflineSyncService? offline})
    : _offline = offline;

  final SupabaseClient _client;
  final OfflineSyncService? _offline;
  static const _uuid = Uuid();
  Store? _store;
  List<Product>? _productCache;
  List<Sale>? _saleCache;
  bool _offlineQueueSuppressed = false;

  String get _userId {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AppException('Sessão expirada. Entre novamente.');
    }
    return user.id;
  }

  String? get _userIdOrNull => _client.auth.currentUser?.id;

  @override
  Future<T> withoutOfflineQueue<T>(Future<T> Function() action) async {
    final previous = _offlineQueueSuppressed;
    _offlineQueueSuppressed = true;
    try {
      return await action();
    } finally {
      _offlineQueueSuppressed = previous;
    }
  }

  bool get _canQueueOffline => !_offlineQueueSuppressed && _offline != null;

  Future<Store> _ensureStore() async {
    if (_store != null) return _store!;
    final userId = _userId;

    // Primeiro tenta pelo vinculo de equipe (store_members), depois pela posse.
    final membership = await _client
        .from('store_members')
        .select('store_id')
        .eq('user_id', userId)
        .order('created_at', ascending: true)
        .limit(1)
        .maybeSingle();
    if (membership != null) {
      final row = await _client
          .from('stores')
          .select()
          .eq('id', membership['store_id'] as String)
          .isFilter('deleted_at', null)
          .maybeSingle();
      if (row != null) {
        _store = Store.fromMap(row);
        return _store!;
      }
    }

    final existing = await _client
        .from('stores')
        .select()
        .eq('owner_id', userId)
        .isFilter('deleted_at', null)
        .limit(1)
        .maybeSingle();
    if (existing != null) {
      _store = Store.fromMap(existing);
      return _store!;
    }
    throw const AppException(
      'Nenhuma loja ativa encontrada para esta conta. Fale com o suporte.',
    );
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
    try {
      final payload = await _client.rpc<dynamic>(
        'public_storefront',
        params: {'p_slug': slug},
      );
      if (payload is Map) {
        return Store.fromMap(Map<String, dynamic>.from(payload));
      }
      if (payload == null) throw const AppException('Loja não encontrada.');
    } catch (error) {
      if (error is AppException) rethrow;
      // Fallback apenas quando a RPC ainda nao existe (projeto sem migration).
      if (!_isMissingFunction(error)) rethrow;
    }

    final row = await _client
        .from('stores')
        .select(
          'id,name,slug,owner_name,logo_url,cover_url,description,store_title,bio,'
          'whatsapp,phone,city,state,zip_code,street,address_number,address_complement,'
          'neighborhood,primary_color,storefront_theme,cta_color_preset,sync_products',
        )
        .eq('slug', slug)
        .eq('is_public', true)
        .isFilter('deleted_at', null)
        .maybeSingle();
    if (row == null) throw const AppException('Loja não encontrada.');
    return Store.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<List<Product>> getPublicProducts(String slug) async {
    try {
      final rows = await _client.rpc<List<dynamic>>(
        'public_storefront_products',
        params: {'p_slug': slug},
      );
      return rows
          .map((e) => Product.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (error) {
      // Fallback apenas quando a RPC ainda nao existe (projeto sem migration).
      if (!_isMissingFunction(error)) rethrow;
    }

    final store = await getPublicStore(slug);
    final rows = await _client
        .from('products')
        .select(
          'id,store_id,name,description,category,image_url,image_urls,condition,'
          'price_cents,stock_quantity,status,brand,model,storage,ram,battery_health,'
          'dual_sim,location,negotiation_mode,trade_min_cash_cents,'
          'trade_accept_same_category,trade_accept_other_categories,'
          'trade_accepted_categories,trade_accept_custom_proposals,trade_notes,'
          'created_at',
        )
        .eq('store_id', store.id)
        .eq('status', 'AVAILABLE')
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);
    return rows
        .map((e) => Product.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<List<StorePhoto>> getStorePhotos(String storeId) async {
    final rows = await _client
        .from('store_photos')
        .select()
        .eq('store_id', storeId)
        .order('sort_order')
        .order('created_at');
    return rows
        .map((row) => StorePhoto.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  @override
  Future<void> addStorePhoto(
    String storeId, {
    required String url,
    String? storagePath,
  }) async {
    await _client.from('store_photos').insert({
      'store_id': storeId,
      'url': url,
      'storage_path': storagePath,
    });
  }

  @override
  Future<void> deleteStorePhoto(String id) async {
    await _client.from('store_photos').delete().eq('id', id);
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
      await _offline?.cacheProducts(_userId, _productCache!);
      return List.unmodifiable(_productCache!);
    } catch (error) {
      final userId = _userIdOrNull;
      final cached = userId == null
          ? null
          : await _offline?.cachedProducts(userId);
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
    final localProduct = product.id.isEmpty
        ? product.copyWith(id: _uuid.v4())
        : product;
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
      if (isNetworkError(error) && _canQueueOffline) {
        await _offline!.enqueueProductSave(_userId, localProduct);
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
      if (isNetworkError(error) && _canQueueOffline) {
        await _offline!.enqueueProductDelete(_userId, id);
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
    final path =
        '$_storeId/products/$productId-${DateTime.now().millisecondsSinceEpoch}.$extension';
    await _client.storage
        .from('product-images')
        .uploadBinary(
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
    await _client.storage
        .from('store-assets')
        .uploadBinary(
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
      if (from != null)
        query = query.gte('sold_at', from.toUtc().toIso8601String());
      if (to != null)
        query = query.lte('sold_at', to.toUtc().toIso8601String());
      final rows = await query.order('sold_at', ascending: false);
      _saleCache = rows.map((row) {
        final items = (row['sale_items'] as List<dynamic>? ?? [])
            .map((e) => SaleItem.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
        return Sale.fromMap(Map<String, dynamic>.from(row), items: items);
      }).toList();
      await _offline?.cacheSales(_userId, _saleCache!);
      return List.unmodifiable(_saleCache!);
    } catch (error) {
      final userId = _userIdOrNull;
      final cached = userId == null
          ? null
          : await _offline?.cachedSales(userId, from: from, to: to);
      if (cached != null && cached.isNotEmpty) return cached;
      rethrow;
    }
  }

  @override
  Future<Sale> saveSale(Sale sale) async {
    final clientMutationId =
        (sale.clientMutationId == null || sale.clientMutationId!.isEmpty)
        ? _uuid.v4()
        : sale.clientMutationId!;
    final localSale = sale.copyWith(clientMutationId: clientMutationId);
    try {
      await _ensureStore();
      final result = await _client.rpc<Map<String, dynamic>>(
        'create_sale',
        params: {
          'p_store_id': _storeId,
          'p_customer_id': localSale.customerId.isEmpty
              ? null
              : localSale.customerId,
          'p_customer_name': localSale.customerName,
          'p_customer_phone': localSale.customerPhone,
          'p_payment_type': localSale.paymentType.value,
          'p_delivery_type': localSale.deliveryType,
          'p_warranty_days': localSale.warrantyDays,
          'p_notes': localSale.notes,
          'p_due_date': localSale.dueDate?.toUtc().toIso8601String(),
          'p_installments': localSale.installments,
          'p_sold_at': localSale.soldAt.toUtc().toIso8601String(),
          'p_client_mutation_id': clientMutationId,
          'p_items': localSale.items
              .map(
                (e) => {
                  'product_id': e.productId,
                  'product_name': e.productName,
                  'quantity': e.quantity,
                  'unit_price_cents': e.unitPriceCents,
                  'unit_cost_cents': e.unitCostCents,
                  'image_url': e.imageUrl,
                },
              )
              .toList(),
        },
      );
      _saleCache = null;
      _productCache = null;
      return Sale.fromMap(result, items: localSale.items);
    } catch (error) {
      if (isNetworkError(error) && _canQueueOffline) {
        await _offline!.enqueueSale(_userId, localSale);
        return localSale;
      }
      rethrow;
    }
  }

  @override
  Future<List<Fiado>> getFiados({DateTime? from, DateTime? to}) async {
    try {
      await _ensureStore();
      var query = _client
          .from('fiados')
          .select('*, fiado_installments(*)')
          .eq('store_id', _storeId);
      if (from != null)
        query = query.gte('created_at', from.toUtc().toIso8601String());
      if (to != null)
        query = query.lte('created_at', to.toUtc().toIso8601String());
      final rows = await query.order('created_at', ascending: false);
      final list = rows.map((row) {
        final installments =
            (row['fiado_installments'] as List<dynamic>? ?? [])
                .map(
                  (e) => FiadoInstallment.fromMap(
                    Map<String, dynamic>.from(e as Map),
                  ),
                )
                .toList()
              ..sort((a, b) => a.number.compareTo(b.number));
        return Fiado.fromMap(
          Map<String, dynamic>.from(row),
          installments: installments,
        );
      }).toList();
      await _offline?.cacheFiados(_userId, list);
      return list;
    } catch (error) {
      final userId = _userIdOrNull;
      final cached = userId == null
          ? null
          : await _offline?.cachedFiados(userId, from: from, to: to);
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
      final saved = await _client
          .from('fiados')
          .upsert(payload)
          .select()
          .single();
      if (local.installments.isNotEmpty) {
        final rows = local.installments
            .map((e) => e.toMap()..['fiado_id'] = local.id)
            .toList();
        await _client.from('fiado_installments').upsert(rows);
      }
      return Fiado.fromMap(saved, installments: local.installments);
    } catch (error) {
      if (isNetworkError(error) && _canQueueOffline) {
        await _offline!.enqueueFiado(_userId, local);
        return local;
      }
      rethrow;
    }
  }

  @override
  Future<void> registerFiadoPayment(
    String fiadoId,
    int amountCents, {
    DateTime? paidAt,
  }) async {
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
      if (isNetworkError(error) && _canQueueOffline) {
        await _offline!.enqueueFiadoPayment(_userId, fiadoId, amountCents);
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
    final saved = await _client
        .from('service_orders')
        .upsert(payload)
        .select()
        .single();
    return ServiceOrder.fromMap(saved);
  }

  @override
  Future<void> updateServiceOrderStatus(
    String id,
    ServiceOrderStatus status,
  ) async {
    await _ensureStore();
    await _client
        .from('service_orders')
        .update({
          'status': status.value,
          'delivered_at': status == ServiceOrderStatus.delivered
              ? DateTime.now().toUtc().toIso8601String()
              : null,
        })
        .eq('store_id', _storeId)
        .eq('id', id);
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
    final saved = await _client
        .from('warranties')
        .upsert(payload)
        .select()
        .single();
    return Warranty.fromMap(saved);
  }

  @override
  Future<String> uploadDocumentPdf({
    required Uint8List bytes,
    required String filename,
  }) async {
    await _ensureStore();
    final path =
        '$_storeId/${DateTime.now().millisecondsSinceEpoch}-$filename.pdf';
    await _client.storage
        .from('documents')
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'application/pdf',
            upsert: false,
          ),
        );
    return path;
  }

  @override
  Future<void> saveDocumentRecord({
    required String type,
    String? referenceType,
    String? referenceId,
    required String number,
    required Map<String, dynamic> metadata,
    String? storagePath,
  }) async {
    await _ensureStore();
    await _client.from('documents').insert({
      'store_id': _storeId,
      'type': type,
      'reference_type': referenceType,
      'reference_id': referenceId,
      'number': number,
      'metadata': metadata,
      'storage_path': storagePath,
      'issued_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<List<RadarSearch>> getSearches() async {
    await _ensureStore();
    final rows = await _client
        .from('radar_searches')
        .select('*, opportunities(count)')
        .eq('store_id', _storeId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);
    return rows.map((row) {
      final map = Map<String, dynamic>.from(row);
      final counts = map['opportunities'];
      if (counts is List && counts.isNotEmpty && counts.first is Map) {
        map['opportunities_count'] =
            (Map<String, dynamic>.from(counts.first)['count'] as num?)
                ?.toInt() ??
            0;
      }
      return RadarSearch.fromMap(map);
    }).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> runSearch({
    required String storeId,
    String? searchId,
  }) async {
    final response = await _client.functions.invoke(
      'radar-run',
      body: {'store_id': storeId, if (searchId != null) 'search_id': searchId},
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    return (data['results'] as List<dynamic>? ?? [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  @override
  Future<RadarSearch> saveSearch(RadarSearch search) async {
    await _ensureStore();
    final payload = search.toMap()
      ..['store_id'] = _storeId
      ..['id'] = search.id.isEmpty ? _uuid.v4() : search.id
      ..['updated_at'] = DateTime.now().toUtc().toIso8601String();
    final saved = await _client
        .from('radar_searches')
        .upsert(payload)
        .select()
        .single();
    return RadarSearch.fromMap(saved);
  }

  @override
  Future<void> toggleSearch(String id, bool active) async {
    await _ensureStore();
    await _client
        .from('radar_searches')
        .update({'active': active})
        .eq('store_id', _storeId)
        .eq('id', id);
  }

  @override
  Future<void> deleteSearch(String id) async {
    await _ensureStore();
    await _client
        .from('radar_searches')
        .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
        .eq('store_id', _storeId)
        .eq('id', id);
    await _client
        .from('opportunities')
        .delete()
        .eq('store_id', _storeId)
        .eq('search_id', id);
    await _client
        .from('search_runs')
        .delete()
        .eq('store_id', _storeId)
        .eq('search_id', id);
  }

  @override
  Future<List<Opportunity>> getOpportunities({String? searchId}) async {
    await _ensureStore();
    String city = '';
    if (searchId != null) {
      final search = await _client
          .from('radar_searches')
          .select('city')
          .eq('store_id', _storeId)
          .eq('id', searchId)
          .maybeSingle();
      city = (search?['city'] as String? ?? '').trim();
    }
    var query = _client.from('opportunities').select().eq('store_id', _storeId);
    if (searchId != null) query = query.eq('search_id', searchId);
    final rows = await query.order('found_at', ascending: false);
    final opportunities = rows.map((e) => Opportunity.fromMap(e)).toList();
    if (city.isEmpty) return opportunities;
    return opportunities
        .where((item) => _locationMatchesCity(item.location, city))
        .toList();
  }

  @override
  Future<void> updateOpportunityStatus(
    String id,
    OpportunityStatus status,
  ) async {
    await _ensureStore();
    await _client
        .from('opportunities')
        .update({'status': status.name.toUpperCase()})
        .eq('store_id', _storeId)
        .eq('id', id);
  }

  @override
  Future<bool> hasMarketplaceTerms() async {
    try {
      final value = await _client.rpc<dynamic>('marketplace_has_terms');
      return value == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> acceptMarketplaceTerms() async {
    await _client.rpc('accept_marketplace_terms');
  }

  @override
  Future<List<MarketplaceListing>> getMarketplaceFeed() async {
    final rows = await _client.rpc<List<dynamic>>(
      'marketplace_feed',
      params: {'p_limit': 100, 'p_offset': 0},
    );
    return rows
        .map(
          (row) =>
              MarketplaceListing.fromMap(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  @override
  Future<void> publishMarketplaceListing({
    required String productId,
    required int priceCents,
    String description = '',
  }) async {
    await _client.rpc(
      'publish_marketplace_listing',
      params: {
        'p_product_id': productId,
        'p_price_cents': priceCents,
        'p_description': description,
      },
    );
  }

  @override
  Future<void> unpublishMarketplaceListing(String listingId) async {
    await _client.rpc(
      'unpublish_marketplace_listing',
      params: {'p_listing_id': listingId},
    );
  }

  @override
  Future<NegotiationTarget?> getNegotiationTarget(String productId) async {
    if (productId.trim().isEmpty) return null;
    final payload = await _client.rpc<dynamic>(
      'product_negotiation_detail',
      params: {'p_product_id': productId},
    );
    if (payload is Map) {
      return NegotiationTarget.fromMap(Map<String, dynamic>.from(payload));
    }
    return null;
  }

  @override
  Future<List<ProductProposal>> getProposals() async {
    final rows = await _client
        .from('product_proposals')
        .select()
        .order('created_at', ascending: false)
        .limit(300);
    return rows
        .map((row) => ProductProposal.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  @override
  Future<ProductProposal?> getProposal(String id) async {
    final row = await _client
        .from('product_proposals')
        .select()
        .eq('id', id)
        .maybeSingle();
    return row == null
        ? null
        : ProductProposal.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<ProposalThread?> getProposalThread(String proposalId) async {
    final seed = await getProposal(proposalId);
    if (seed == null) return null;
    final threadId = seed.effectiveThreadId;
    final proposalRows = await _client
        .from('product_proposals')
        .select()
        .eq('thread_id', threadId)
        .order('offer_round', ascending: true)
        .order('created_at', ascending: true);
    final proposals = proposalRows
        .map((row) => ProductProposal.fromMap(Map<String, dynamic>.from(row)))
        .toList();
    List<ProductProposalEvent> events = const [];
    try {
      final eventRows = await _client
          .from('product_proposal_events')
          .select()
          .eq('thread_id', threadId)
          .order('created_at', ascending: true);
      events = eventRows
          .map(
            (row) =>
                ProductProposalEvent.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList();
    } catch (_) {
      // Historico indisponivel nao deve impedir a visualizacao da thread.
    }
    if (proposals.isEmpty) return null;
    return ProposalThread(proposals: proposals, events: events);
  }

  Map<String, dynamic> _proposalDraftParams(ProductProposalDraft draft) {
    return {
      'p_offer_type': draft.offerType.value,
      'p_offered_product_id': draft.offerType.includesProduct
          ? draft.offeredProductId
          : null,
      'p_offered_source': draft.offerType.includesProduct
          ? draft.offeredSource?.value
          : null,
      'p_offered_name': draft.offerType.includesProduct
          ? draft.offeredProductName
          : '',
      'p_offered_description': draft.offerType.includesProduct
          ? draft.offeredProductDescription
          : '',
      'p_offered_category': draft.offerType.includesProduct
          ? draft.offeredProductCategory
          : null,
      'p_offered_condition': draft.offerType.includesProduct
          ? draft.offeredProductCondition
          : 'Usado',
      'p_offered_estimated_cents': draft.offerType.includesProduct
          ? draft.offeredProductEstimatedCents
          : 0,
      'p_offered_image_urls': draft.offerType.includesProduct
          ? draft.offeredProductImageUrls
          : const <String>[],
      'p_cash_cents': draft.offerType.includesCash ? draft.cashCents : 0,
      'p_message': draft.message,
    };
  }

  @override
  Future<ProductProposal> submitProductProposal(
    ProductProposalDraft draft,
  ) async {
    try {
      final payload = await _client.rpc<dynamic>(
        'submit_product_proposal',
        params: {
          'p_product_id': draft.productId,
          ..._proposalDraftParams(draft),
        },
      );
      if (payload is Map) {
        return ProductProposal.fromMap(Map<String, dynamic>.from(payload));
      }
      throw const AppException('Não foi possível enviar a proposta.');
    } catch (error) {
      _throwNegotiationError(error);
    }
  }

  @override
  Future<ProductProposal> counterProductProposal({
    required String proposalId,
    required ProductProposalDraft draft,
  }) async {
    try {
      final payload = await _client.rpc<dynamic>(
        'counter_product_proposal',
        params: {
          'p_proposal_id': proposalId,
          ..._proposalDraftParams(draft),
        },
      );
      if (payload is Map) {
        return ProductProposal.fromMap(Map<String, dynamic>.from(payload));
      }
      throw const AppException('Não foi possível enviar a contraproposta.');
    } catch (error) {
      _throwNegotiationError(error);
    }
  }

  @override
  Future<void> respondProductProposal(
    String proposalId,
    ProposalStatus status, {
    String message = '',
  }) async {
    try {
      await _client.rpc(
        'respond_product_proposal',
        params: {
          'p_proposal_id': proposalId,
          'p_status': status.value,
          'p_message': message,
        },
      );
    } catch (error) {
      _throwNegotiationError(error);
    }
  }

  @override
  Future<void> cancelProductProposal(String proposalId) async {
    try {
      await _client.rpc(
        'cancel_product_proposal',
        params: {'p_proposal_id': proposalId},
      );
    } catch (error) {
      _throwNegotiationError(error);
    }
  }

  @override
  Future<String> uploadProposalImage({
    required Uint8List bytes,
    required String extension,
  }) async {
    final userId = _userId;
    final contentType = switch (extension.toLowerCase()) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
    final path =
        'proposals/$userId/${_uuid.v4()}-${DateTime.now().millisecondsSinceEpoch}.$extension';
    await _client.storage
        .from('product-images')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return _client.storage.from('product-images').getPublicUrl(path);
  }

  @override
  Future<VipSupplierDirectory> getVipSupplierDirectory() async {
    final access = await _client.rpc<dynamic>('vip_suppliers_has_access');
    final hasAccess = access == true;
    final settingsRow = await _client
        .from(
          hasAccess ? 'vip_supplier_settings' : 'vip_supplier_public_settings',
        )
        .select()
        .limit(1)
        .maybeSingle();
    final purchaseRow = await _client
        .from('vip_supplier_purchases')
        .select('status')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    var suppliers = <VipSupplier>[];
    if (hasAccess) {
      final rows = await _client
          .from('vip_suppliers')
          .select()
          .eq('is_active', true)
          .order('sort_order', ascending: true)
          .order('name', ascending: true);
      suppliers = rows
          .map((row) => VipSupplier.fromMap(Map<String, dynamic>.from(row)))
          .toList();
    }
    return VipSupplierDirectory(
      settings: VipSupplierSettings.fromMap(
        Map<String, dynamic>.from(settingsRow ?? const {}),
      ),
      suppliers: suppliers,
      hasAccess: hasAccess,
      purchaseStatus: purchaseRow?['status'] as String?,
    );
  }

  @override
  Future<String> importOpportunityAsProduct(
    String opportunityId, {
    int costCents = 0,
    int priceCents = 0,
  }) async {
    final result = await _client.rpc<dynamic>(
      'import_opportunity_as_product',
      params: {
        'p_opportunity_id': opportunityId,
        'p_cost_cents': costCents,
        'p_price_cents': priceCents,
      },
    );
    _productCache = null;
    return result.toString();
  }

  @override
  Future<DashboardStats> getDashboard({DateTime? from, DateTime? to}) async {
    final start =
        from ?? DateTime(DateTime.now().year, DateTime.now().month, 1);
    final end =
        to ??
        DateTime(DateTime.now().year, DateTime.now().month + 1, 0, 23, 59);
    try {
      await _ensureStore();
      final result = await _client.rpc<Map<String, dynamic>>(
        'dashboard_stats',
        params: {
          'p_store_id': _storeId,
          'p_from': start.toUtc().toIso8601String(),
          'p_to': end.toUtc().toIso8601String(),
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
        openServiceOrders:
            (result['open_service_orders'] as num?)?.toInt() ?? 0,
        activeWarranties: (result['active_warranties'] as num?)?.toInt() ?? 0,
        opportunitiesCount:
            (result['opportunities_count'] as num?)?.toInt() ?? 0,
        periodStart: start,
        periodEnd: end,
      );
    } catch (error) {
      final userId = _userIdOrNull;
      if (userId == null || _offline == null) rethrow;
      final sales = await _offline.cachedSales(userId, from: start, to: end);
      final products = await _offline.cachedProducts(userId);
      final fiados = await _offline.cachedFiados(userId);
      if (sales.isEmpty && products.isEmpty && fiados.isEmpty) rethrow;
      final revenue = sales.fold(0, (sum, sale) => sum + sale.totalCents);
      final soldProfit = sales.fold(0, (sum, sale) => sum + sale.profitCents);
      final stockValue = products.fold(
        0,
        (sum, product) => sum + product.totalCostCents * product.stockQuantity,
      );
      final soldCount = sales.fold(0, (sum, sale) => sum + sale.itemCount);
      final openFiado = fiados
          .where((fiado) => fiado.remainingCents > 0)
          .fold(0, (sum, fiado) => sum + fiado.remainingCents);
      return DashboardStats(
        revenueCents: revenue,
        investmentCents: stockValue,
        stockValueCents: stockValue,
        soldCount: soldCount,
        profitCents: soldProfit,
        goalCents: 0,
        salesCount: sales.length,
        productsCount: products.length,
        openFiadoCents: openFiado,
        openServiceOrders: 0,
        activeWarranties: 0,
        opportunitiesCount: 0,
        periodStart: start,
        periodEnd: end,
      );
    }
  }

  @override
  Future<List<ChartPoint>> getRevenueSeries({
    DateTime? from,
    DateTime? to,
  }) async {
    final start = from ?? DateTime.now().subtract(const Duration(days: 6));
    final end = to ?? DateTime.now();
    final days = end.difference(start).inDays + 1;
    final sales = await getSales(from: start, to: end);
    return List.generate(days, (index) {
      final date = DateTime(start.year, start.month, start.day + index);
      final total = sales
          .where(
            (s) =>
                s.soldAt.year == date.year &&
                s.soldAt.month == date.month &&
                s.soldAt.day == date.day,
          )
          .fold(0, (sum, s) => sum + s.totalCents);
      return ChartPoint(label: '${date.day}', valueCents: total);
    });
  }

  @override
  Future<int> getBusinessGoal(int year, int month) async {
    await _ensureStore();
    final value = await _client.rpc<dynamic>(
      'get_business_goal',
      params: {'p_store_id': _storeId, 'p_year': year, 'p_month': month},
    );
    return (value as num?)?.toInt() ?? 0;
  }

  @override
  Future<void> setBusinessGoal(int year, int month, int goalCents) async {
    await _ensureStore();
    await _client.rpc(
      'set_business_goal',
      params: {
        'p_store_id': _storeId,
        'p_year': year,
        'p_month': month,
        'p_goal_cents': goalCents,
      },
    );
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
        'PROPOSAL' => NotificationKind.proposal,
        _ => NotificationKind.system,
      };
      return NotificationItem(
        id: row['id'] as String,
        title: row['title'] as String? ?? '',
        body: row['body'] as String? ?? '',
        kind: kind,
        createdAt:
            DateTime.tryParse(row['created_at'] as String? ?? '') ??
            DateTime.now(),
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
  Future<Map<String, dynamic>> getNotificationPreferences() async {
    final row = await _client
        .from('notification_preferences')
        .select()
        .eq('user_id', _userId)
        .maybeSingle();
    return row == null ? <String, dynamic>{} : Map<String, dynamic>.from(row);
  }

  @override
  Future<void> saveNotificationPreferences(Map<String, dynamic> values) async {
    await _client.from('notification_preferences').upsert({
      'user_id': _userId,
      ...values,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<List<Plan>> getPlans() async {
    final rows = await _client
        .from('plans')
        .select()
        .eq('active', true)
        .order('sort_order');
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
        periodStart:
            DateTime.tryParse(map['period_start'] as String? ?? '') ??
            DateTime.now(),
      );
    }).toList();
  }

  @override
  Future<Subscription?> getSubscription() async {
    try {
      await _ensureStore();
    } on AppException {
      return null;
    }
    final rows = await _client
        .from('subscriptions')
        .select()
        .eq('store_id', _storeId)
        .order('created_at', ascending: false)
        .limit(30);
    if (rows.isEmpty) return null;
    final subscriptions = rows
        .map((row) => Subscription.fromMap(row))
        .toList();
    for (final subscription in subscriptions) {
      if (subscription.isActive) return subscription;
    }
    return subscriptions.first;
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
    try {
      await _ensureStore();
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
    } catch (error) {
      if (_isQuotaError(error)) {
        throw const AppException(
          'Sua cota de IA do mês acabou. Faça upgrade para continuar.',
        );
      }
      final fallback = AssistantMessage(
        id: _uuid.v4(),
        role: AssistantRole.assistant,
        content:
            '${LocalAi.assistantReply(message)}\n\n(Resposta local: o provedor de IA não respondeu.)',
        createdAt: DateTime.now(),
      );
      try {
        await _client.from('ai_messages').insert([
          {
            'store_id': _storeId,
            'user_id': _userId,
            'role': 'user',
            'content': message,
          },
          {
            'store_id': _storeId,
            'user_id': _userId,
            'role': 'assistant',
            'content': fallback.content,
          },
        ]);
      } catch (_) {
        // The local answer is still shown even if the offline record fails.
      }
      return fallback;
    }
  }

  @override
  Future<ImeiValidation> validateImei(String imei) async {
    try {
      await _ensureStore();
      final response = await _client.functions.invoke(
        'imei-validate',
        body: {
          'store_id': _storeId,
          'imei': imei.replaceAll(RegExp(r'\D'), ''),
        },
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      return ImeiValidation(
        result: data['result'] as String? ?? LocalAi.imei(imei).result,
        regular: data['regular'] as bool?,
        provider: data['provider'] as String? ?? 'infosimples',
      );
    } catch (error) {
      if (_isQuotaError(error)) {
        throw const AppException(
          'Sua cota de consultas de IMEI do mês acabou.',
        );
      }
      final local = LocalAi.imei(imei);
      return ImeiValidation(
        result: local.result,
        regular: local.regular,
        provider: 'local',
        isFallback: true,
      );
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
        .limit(100);
    final seen = <String>{};
    final result = <Map<String, dynamic>>[];
    for (final row in rows) {
      final map = Map<String, dynamic>.from(row);
      final imei = map['imei'] as String? ?? '';
      if (imei.isEmpty || seen.add(imei)) result.add(map);
    }
    return result.take(50).toList();
  }

  @override
  Future<String> generateAdCopy({
    required String product,
    required String condition,
    required String price,
    required String platform,
    String? details,
  }) async {
    try {
      await _ensureStore();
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
    } catch (error) {
      if (_isQuotaError(error)) {
        throw const AppException(
          'Sua cota de IA do mês acabou. Faça upgrade para continuar.',
        );
      }
      return '${LocalAi.adCopy(product: product, condition: condition, price: price, platform: platform, details: details)}\n\n(Geração local: o provedor de IA não respondeu.)';
    }
  }

  @override
  Future<List<AdGeneration>> getAdGenerations() async {
    await _ensureStore();
    final rows = await _client
        .from('ai_generations')
        .select()
        .eq('store_id', _storeId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows
        .map((row) => AdGeneration.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  @override
  Future<AdGeneration> saveAdGeneration(AdGeneration generation) async {
    await _ensureStore();
    final row = await _client
        .from('ai_generations')
        .insert({
          'store_id': _storeId,
          'product': generation.product,
          'platform': generation.platform,
          'content': generation.content,
        })
        .select()
        .single();
    return AdGeneration.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<void> deleteAdGeneration(String id) async {
    await _ensureStore();
    await _client
        .from('ai_generations')
        .delete()
        .eq('store_id', _storeId)
        .eq('id', id);
  }

  @override
  Future<void> signOut() async {
    final userId = _userIdOrNull;
    if (userId != null) {
      await _offline?.clearUser(userId);
    }
    await _client.auth.signOut();
    _store = null;
    _productCache = null;
    _saleCache = null;
  }
}

bool _isQuotaError(Object error) {
  if (error is FunctionException && error.status == 429) return true;
  final text = error.toString().toLowerCase();
  return text.contains('quota') || text.contains('cota');
}

bool _isMissingFunction(Object error) {
  if (error is PostgrestException) {
    final message = error.message.toLowerCase();
    return error.code == 'PGRST202' ||
        message.contains('could not find the function') ||
        message.contains('schema cache');
  }
  return false;
}

Never _throwNegotiationError(Object error) {
  if (error is AppException) throw error;
  final text = error.toString();
  if (text.contains('pending_proposal_exists')) {
    throw const AppException(
      'Você já tem uma proposta pendente para este produto. Aguarde a resposta ou cancele a atual.',
    );
  }
  if (text.contains('proposal already answered')) {
    throw const AppException('Esta proposta já foi respondida.');
  }
  if (text.contains('proposal not found')) {
    throw const AppException('Proposta não encontrada.');
  }
  if (text.contains('minimum cash amount')) {
    throw const AppException(
      'O valor em dinheiro está abaixo do mínimo aceito pelo vendedor.',
    );
  }
  if (text.contains('category is not accepted')) {
    throw const AppException(
      'O vendedor não aceita produtos dessa categoria na troca.',
    );
  }
  if (text.contains('at least one photo')) {
    throw const AppException(
      'Adicione ao menos uma foto do produto oferecido.',
    );
  }
  if (text.contains('seller counter must describe')) {
    throw const AppException(
      'Na contraproposta, descreva o produto que você espera receber.',
    );
  }
  if (text.contains('cannot propose to your own product')) {
    throw const AppException(
      'Não é possível enviar proposta para o próprio produto.',
    );
  }
  if (text.contains('only accepts cash') ||
      text.contains('only accepts trade') ||
      text.contains('requires trade plus cash')) {
    throw const AppException(
      'Este anúncio não aceita esse tipo de proposta.',
    );
  }
  if (text.contains('product is not available') ||
      text.contains('product not found') ||
      text.contains('offered product is not available')) {
    throw const AppException(
      'Este produto não está mais disponível para negociação.',
    );
  }
  if (text.contains('not allowed')) {
    throw const AppException(
      'Você não tem permissão para realizar esta ação.',
    );
  }
  if (text.contains('invalid offer type') ||
      text.contains('cash amount must be positive')) {
    throw const AppException('Revise os valores da proposta e tente novamente.');
  }
  throw AppException(friendlyError(error));
}

String _normalizePlace(String value) {
  const accents = 'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ';
  const plain = 'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC';
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    final char = String.fromCharCode(rune);
    final index = accents.indexOf(char);
    buffer.write(index >= 0 ? plain[index] : char);
  }
  return buffer.toString().toLowerCase().trim();
}

bool _locationMatchesCity(String location, String city) {
  final normalizedLocation = _normalizePlace(location);
  final normalizedCity = _normalizePlace(city);
  if (normalizedLocation.isEmpty || normalizedCity.isEmpty) return false;
  final first = _normalizePlace(location.split(',').first);
  return normalizedLocation.contains(normalizedCity) ||
      first == normalizedCity ||
      first.contains(normalizedCity) ||
      normalizedCity.contains(first);
}
