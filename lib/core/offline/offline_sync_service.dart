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

  Future<void> cacheProducts(String userId, List<Product> products) async {
    await _db.cacheProducts(
      products
          .map(
            (product) => CachedProductsCompanion.insert(
              id: product.id,
              userId: Value(userId),
              storeId: product.storeId,
              data: jsonEncode(product.toMap()),
              dirty: const Value(false),
            ),
          )
          .toList(),
    );
  }

  Future<List<Product>> cachedProducts(String userId) async {
    final rows = await _db.allProducts(userId);
    return rows.map((row) => Product.fromMap(jsonDecode(row.data) as Map<String, dynamic>)).toList();
  }

  Future<void> cacheSales(String userId, List<Sale> sales) async {
    await _db.cacheSales(
      sales
          .map(
            (sale) => CachedSalesCompanion.insert(
              id: sale.id,
              userId: Value(userId),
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

  Future<List<Sale>> cachedSales(String userId, {DateTime? from, DateTime? to}) async {
    final rows = await _db.allSales(userId);
    final sales = rows.map((row) {
      final map = jsonDecode(row.data) as Map<String, dynamic>;
      final items = (map['items'] as List<dynamic>? ?? [])
          .map((item) => SaleItem.fromMap(Map<String, dynamic>.from(item as Map)))
          .toList();
      return Sale.fromMap(map, items: items);
    });
    return sales.where((sale) {
      if (from != null && sale.soldAt.isBefore(from)) return false;
      if (to != null && sale.soldAt.isAfter(to)) return false;
      return true;
    }).toList();
  }

  Future<void> cacheFiados(String userId, List<Fiado> fiados) async {
    await _db.cacheFiados(
      fiados
          .map(
            (fiado) => CachedFiadosCompanion.insert(
              id: fiado.id,
              userId: Value(userId),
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

  Future<List<Fiado>> cachedFiados(String userId, {DateTime? from, DateTime? to}) async {
    final rows = await _db.allFiados(userId);
    final fiados = rows.map((row) {
      final map = jsonDecode(row.data) as Map<String, dynamic>;
      final installments = (map['installments'] as List<dynamic>? ?? [])
          .map((item) => FiadoInstallment.fromMap(Map<String, dynamic>.from(item as Map)))
          .toList();
      return Fiado.fromMap(map, installments: installments);
    });
    return fiados.where((fiado) {
      if (from != null && fiado.createdAt.isBefore(from)) return false;
      if (to != null && fiado.createdAt.isAfter(to)) return false;
      return true;
    }).toList();
  }

  Future<void> enqueueProductSave(String userId, Product product) =>
      _enqueue(userId, 'product', 'save', product.toMap());

  Future<void> enqueueProductDelete(String userId, String id) =>
      _enqueue(userId, 'product', 'delete', {'id': id});

  Future<void> enqueueSale(String userId, Sale sale) => _enqueue(userId, 'sale', 'save', {
        ...sale.toMap(),
        'items': sale.items.map((item) => item.toMap()).toList(),
      });

  Future<void> enqueueFiado(String userId, Fiado fiado) => _enqueue(userId, 'fiado', 'save', {
        ...fiado.toMap(),
        'installments': fiado.installments.map((item) => item.toMap()).toList(),
      });

  Future<void> enqueueFiadoPayment(String userId, String fiadoId, int amountCents) =>
      _enqueue(userId, 'fiado', 'payment', {
        'fiado_id': fiadoId,
        'amount_cents': amountCents,
      });

  Future<void> _enqueue(
    String userId,
    String entity,
    String action,
    Map<String, dynamic> payload,
  ) async {
    final id = _uuid.v4();
    await _db.enqueue(
      id: id,
      userId: userId,
      entity: entity,
      action: action,
      payload: jsonEncode(payload),
      clientMutationId: id,
    );
  }

  Future<int> pendingCount(String userId) => _db.pendingCount(userId);

  Future<void> clearUser(String userId) => _db.clearUser(userId);

  Future<int> sync(AppRepository remote, String userId) async {
    final entries = await _db.pendingOutbox(userId);
    var synced = 0;
    for (final entry in entries) {
      try {
        final payload = jsonDecode(entry.payload) as Map<String, dynamic>;
        // Sem fila offline durante o replay: falha de rede precisa propagar
        // para aplicar o backoff em vez de re-enfileirar a mesma mutacao.
        await remote.withoutOfflineQueue(() async {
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
        });
        await _db.removeOutbox(entry.id);
        synced++;
      } catch (_) {
        await _db.markOutboxAttempt(entry.id, entry.attempts + 1);
      }
    }
    return synced;
  }
}
