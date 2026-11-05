import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'offline_database.g.dart';

class OutboxEntries extends Table {
  TextColumn get id => text()();
  TextColumn get entity => text()();
  TextColumn get action => text()();
  TextColumn get payload => text()();
  TextColumn get clientMutationId => text().unique()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextRetryAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class CachedProducts extends Table {
  TextColumn get id => text()();
  TextColumn get storeId => text()();
  TextColumn get data => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get dirty => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class CachedSales extends Table {
  TextColumn get id => text()();
  TextColumn get storeId => text()();
  TextColumn get data => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get dirty => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class CachedFiados extends Table {
  TextColumn get id => text()();
  TextColumn get storeId => text()();
  TextColumn get data => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get dirty => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [OutboxEntries, CachedProducts, CachedSales, CachedFiados])
class OfflineDatabase extends _$OfflineDatabase {
  OfflineDatabase() : super(driftDatabase(name: 'brique_offline'));

  @override
  int get schemaVersion => 1;

  Future<void> enqueue({
    required String id,
    required String entity,
    required String action,
    required String payload,
    required String clientMutationId,
  }) async {
    await into(outboxEntries).insertOnConflictUpdate(
      OutboxEntriesCompanion.insert(
        id: id,
        entity: entity,
        action: action,
        payload: payload,
        clientMutationId: clientMutationId,
      ),
    );
  }

  Future<List<OutboxEntry>> pendingOutbox() {
    return (select(outboxEntries)
          ..where((table) =>
              table.nextRetryAt.isNull() |
              table.nextRetryAt.isSmallerOrEqualValue(DateTime.now()))
          ..orderBy([(table) => OrderingTerm.asc(table.createdAt)]))
        .get();
  }

  Future<void> removeOutbox(String id) async {
    await (delete(outboxEntries)..where((table) => table.id.equals(id))).go();
  }

  Future<void> markOutboxAttempt(String id, int attempts) async {
    await (update(outboxEntries)..where((table) => table.id.equals(id))).write(
      OutboxEntriesCompanion(
        attempts: Value(attempts),
        nextRetryAt: Value(
          DateTime.now().add(Duration(seconds: (attempts.clamp(1, 8) * 15))),
        ),
      ),
    );
  }

  Future<void> cacheProducts(List<CachedProductsCompanion> rows) async {
    await batch((batch) {
      batch.insertAllOnConflictUpdate(cachedProducts, rows);
    });
  }

  Future<List<CachedProduct>> allProducts() => select(cachedProducts).get();

  Future<void> cacheSales(List<CachedSalesCompanion> rows) async {
    await batch((batch) {
      batch.insertAllOnConflictUpdate(cachedSales, rows);
    });
  }

  Future<List<CachedSale>> allSales() =>
      (select(cachedSales)..orderBy([(table) => OrderingTerm.desc(table.updatedAt)])).get();

  Future<void> cacheFiados(List<CachedFiadosCompanion> rows) async {
    await batch((batch) {
      batch.insertAllOnConflictUpdate(cachedFiados, rows);
    });
  }

  Future<List<CachedFiado>> allFiados() =>
      (select(cachedFiados)..orderBy([(table) => OrderingTerm.desc(table.updatedAt)])).get();

  Future<int> pendingCount() async {
    final count = countAll();
    final row = await (selectOnly(outboxEntries)..addColumns([count])).getSingle();
    return row.read(count) ?? 0;
  }
}
