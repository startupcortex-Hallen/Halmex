import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'offline_database.g.dart';

class OutboxEntries extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().withDefault(const Constant(''))();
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
  TextColumn get userId => text().withDefault(const Constant(''))();
  TextColumn get storeId => text()();
  TextColumn get data => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get dirty => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class CachedSales extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().withDefault(const Constant(''))();
  TextColumn get storeId => text()();
  TextColumn get data => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get dirty => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class CachedFiados extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().withDefault(const Constant(''))();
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
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            // Version 2 scopes the local cache by account. Dropping the old
            // rows prevents one user from seeing another user's data.
            await customStatement('drop table if exists outbox_entries');
            await customStatement('drop table if exists cached_products');
            await customStatement('drop table if exists cached_sales');
            await customStatement('drop table if exists cached_fiados');
            await m.createTable(outboxEntries);
            await m.createTable(cachedProducts);
            await m.createTable(cachedSales);
            await m.createTable(cachedFiados);
          }
        },
      );

  Future<void> enqueue({
    required String id,
    required String userId,
    required String entity,
    required String action,
    required String payload,
    required String clientMutationId,
  }) async {
    await into(outboxEntries).insertOnConflictUpdate(
      OutboxEntriesCompanion.insert(
        id: id,
        userId: Value(userId),
        entity: entity,
        action: action,
        payload: payload,
        clientMutationId: clientMutationId,
      ),
    );
  }

  Future<List<OutboxEntry>> pendingOutbox(String userId) {
    return (select(outboxEntries)
          ..where((table) =>
              table.userId.equals(userId) &
              (table.nextRetryAt.isNull() |
                  table.nextRetryAt.isSmallerOrEqualValue(DateTime.now())))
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

  Future<List<CachedProduct>> allProducts(String userId) =>
      (select(cachedProducts)..where((table) => table.userId.equals(userId))).get();

  Future<void> cacheSales(List<CachedSalesCompanion> rows) async {
    await batch((batch) {
      batch.insertAllOnConflictUpdate(cachedSales, rows);
    });
  }

  Future<List<CachedSale>> allSales(String userId) => (select(cachedSales)
        ..where((table) => table.userId.equals(userId))
        ..orderBy([(table) => OrderingTerm.desc(table.updatedAt)]))
      .get();

  Future<void> cacheFiados(List<CachedFiadosCompanion> rows) async {
    await batch((batch) {
      batch.insertAllOnConflictUpdate(cachedFiados, rows);
    });
  }

  Future<List<CachedFiado>> allFiados(String userId) => (select(cachedFiados)
        ..where((table) => table.userId.equals(userId))
        ..orderBy([(table) => OrderingTerm.desc(table.updatedAt)]))
      .get();

  Future<int> pendingCount(String userId) async {
    final count = countAll();
    final row = await (selectOnly(outboxEntries)
          ..addColumns([count])
          ..where(outboxEntries.userId.equals(userId)))
        .getSingle();
    return row.read(count) ?? 0;
  }

  Future<void> clearUser(String userId) async {
    // Limpa apenas caches locais. A outbox pendente e preservada para ser
    // sincronizada quando o mesmo usuario voltar a entrar.
    await (delete(cachedProducts)..where((table) => table.userId.equals(userId))).go();
    await (delete(cachedSales)..where((table) => table.userId.equals(userId))).go();
    await (delete(cachedFiados)..where((table) => table.userId.equals(userId))).go();
  }
}
