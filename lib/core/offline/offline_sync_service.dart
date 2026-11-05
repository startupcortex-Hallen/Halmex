import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../models/fiado.dart';
import '../models/product.dart';
import '../models/sale.dart';
import '../repositories/app_repository.dart';
import 'offline_database.dart';

class OfflineSyncService {
  OfflineSyncService(this._db);

  final OfflineDatabase _db;
  static const _uuid = Uuid();

  Future<void> cacheProducts(List<Product> products) async {
    await _db.cacheProducts(
      products
          .map(
            (product) => CachedProductsCompanion.insert(
              id: product.id,
              storeId: product.storeId,
              data: jsonEncode(product.toMap()),
              dirty: const Value(false),
            ),
          )
          .toList(),
    );
  }

  Future<List<Product>> cachedProducts() async {
    final rows = await _db.allProducts();
    return rows.map((row) => Product.fromMap(jsonDecode(row.data) as Map<String, dynamic>)).toList();
  }

  Future<void> cacheSales(List<Sale> sales) async {
    await _db.cacheSales(
      sales
          .map(
            (sale) => CachedSalesCompanion.insert(
              id: sale.id,
              storeId: sale.storeId,
              data: jsonEncode({
                ...sale.toMap(),
                'items': sale.items.map((item) => item.toMap()).toList(),
              }),
              dirty: const Value(false),
            ),
          )
          .toList(),
    );
  }

  Future<List<Sale>> cachedSales() async {
    final rows = await _db.allSales();
    return rows.map((row) {
      final map = jsonDecode(row.data) as Map<String, dynamic>;
      final items = (map['items'] as List<dynamic>? ?? [])
          .map((item) => SaleItem.fromMap(Map<String, dynamic>.from(item as Map)))
          .toList();
      return Sale.fromMap(map, items: items);
    }).toList();
  }

  Future<void> cacheFiados(List<Fiado> fiados) async {
    await _db.cacheFiados(
      fiados
          .map(
            (fiado) => CachedFiadosCompanion.insert(
              id: fiado.id,
              storeId: fiado.storeId,
              data: jsonEncode({
                ...fiado.toMap(),
                'installments': fiado.installments.map((item) => item.toMap()).toList(),
              }),
              dirty: const Value(false),
            ),
          )
          .toList(),
    );
  }

  Future<List<Fiado>> cachedFiados() async {
    final rows = await _db.allFiados();
    return rows.map((row) {
      final map = jsonDecode(row.data) as Map<String, dynamic>;
      final installments = (map['installments'] as List<dynamic>? ?? [])
          .map((item) => FiadoInstallment.fromMap(Map<String, dynamic>.from(item as Map)))
          .toList();
      return Fiado.fromMap(map, installments: installments);
    }).toList();
  }

  Future<void> enqueueProductSave(Product product) =>
      _enqueue('product', 'save', product.toMap());

  Future<void> enqueueProductDelete(String id) =>
      _enqueue('product', 'delete', {'id': id});

  Future<void> enqueueSale(Sale sale) => _enqueue('sale', 'save', {
        ...sale.toMap(),
        'items': sale.items.map((item) => item.toMap()).toList(),
      });

  Future<void> enqueueFiado(Fiado fiado) => _enqueue('fiado', 'save', {
        ...fiado.toMap(),
        'installments': fiado.installments.map((item) => item.toMap()).toList(),
      });

  Future<void> enqueueFiadoPayment(String fiadoId, int amountCents) =>
      _enqueue('fiado', 'payment', {
        'fiado_id': fiadoId,
        'amount_cents': amountCents,
      });

  Future<void> _enqueue(String entity, String action, Map<String, dynamic> payload) async {
    final id = _uuid.v4();
    await _db.enqueue(
      id: id,
      entity: entity,
      action: action,
      payload: jsonEncode(payload),
      clientMutationId: id,
    );
  }

  Future<int> pendingCount() => _db.pendingCount();

  Future<int> sync(AppRepository remote) async {
    final entries = await _db.pendingOutbox();
    var synced = 0;
    for (final entry in entries) {
      try {
        final payload = jsonDecode(entry.payload) as Map<String, dynamic>;
        switch (entry.entity) {
          case 'product':
            if (entry.action == 'delete') {
              await remote.deleteProduct(payload['id'] as String);
            } else {
              await remote.saveProduct(Product.fromMap(payload));
            }
          case 'sale':
            final items = (payload['items'] as List<dynamic>? ?? [])
                .map((item) => SaleItem.fromMap(Map<String, dynamic>.from(item as Map)))
                .toList();
            await remote.saveSale(Sale.fromMap(payload, items: items));
          case 'fiado':
            if (entry.action == 'payment') {
              await remote.registerFiadoPayment(
                payload['fiado_id'] as String,
                (payload['amount_cents'] as num).toInt(),
              );
            } else {
              final installments = (payload['installments'] as List<dynamic>? ?? [])
                  .map((item) => FiadoInstallment.fromMap(Map<String, dynamic>.from(item as Map)))
                  .toList();
              await remote.saveFiado(Fiado.fromMap(payload, installments: installments));
            }
        }
        await _db.removeOutbox(entry.id);
        synced++;
      } catch (_) {
        await _db.markOutboxAttempt(entry.id, entry.attempts + 1);
      }
    }
    return synced;
  }
}
