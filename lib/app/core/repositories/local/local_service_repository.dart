import 'package:sqflite/sqflite.dart';
import 'package:flutter/foundation.dart';
import '../../services/database/database.dart';
import '../../models/sync/sync_models.dart';

/// Repository for service and required fields operations
class LocalServiceRepository {
  final DatabaseService _db;
  LocalServiceRepository([DatabaseService? db]) : _db = db ?? DatabaseService();

  Future<void> saveService(ServiceModel service) async {
    debugPrint('[LocalServiceRepo] Saving service: ${service.name}');
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.update(
        DbConstants.services,
        {'active': 0},
        where: 'server_id != ?',
        whereArgs: [service.serverId],
      );
      await txn.insert(
        DbConstants.services,
        service.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      await txn.update(
        DbConstants.services,
        service.toDbMap(),
        where: 'server_id = ?',
        whereArgs: [service.serverId],
      );
    });
    debugPrint('[LocalServiceRepo] ✅ Service saved');
  }

  Future<void> saveRequiredFields(
    List<RequiredFieldModel> fields,
    String serviceId,
  ) async {
    debugPrint('[LocalServiceRepo] Saving ${fields.length} required fields...');
    final db = await _db.database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final field in fields) {
        batch.insert(
          DbConstants.requiredFields,
          field.toDbMap(serviceId),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        batch.update(
          DbConstants.requiredFields,
          field.toDbMap(serviceId),
          where: 'server_id = ?',
          whereArgs: [field.serverId],
        );
      }
      await batch.commit(noResult: true);

      await _deleteFieldsExcept(
        txn,
        serviceId: serviceId,
        keepIds: fields.map((field) => field.serverId).toList(),
      );
    });
    debugPrint('[LocalServiceRepo] ✅ Saved ${fields.length} fields');
  }

  Future<void> saveServiceWithFields(ServiceSyncResponse response) async {
    debugPrint(
      '[LocalServiceRepo] ========== SAVE SERVICE & FIELDS ==========',
    );
    debugPrint('[LocalServiceRepo] 📋 Table: ${DbConstants.services}');
    debugPrint('[LocalServiceRepo] Service: ${response.service.name}');
    debugPrint('[LocalServiceRepo] Fields: ${response.requiredFields.length}');

    // Show service details
    debugPrint('[LocalServiceRepo] ------------------------------------------');
    debugPrint('[LocalServiceRepo] 📊 Service Data:');
    debugPrint(
      '[LocalServiceRepo]   - server_id: ${response.service.serverId}',
    );
    debugPrint('[LocalServiceRepo]   - name: ${response.service.name}');
    debugPrint(
      '[LocalServiceRepo]   - description: ${response.service.description}',
    );
    debugPrint('[LocalServiceRepo]   - active: ${response.service.active}');
    debugPrint('[LocalServiceRepo] ------------------------------------------');

    await saveService(response.service);

    // Show sample field
    if (response.requiredFields.isNotEmpty) {
      final sample = response.requiredFields.first;
      debugPrint('[LocalServiceRepo] 📋 Table: ${DbConstants.requiredFields}');
      debugPrint(
        '[LocalServiceRepo] ------------------------------------------',
      );
      debugPrint('[LocalServiceRepo] 📊 Sample Field Data (first record):');
      debugPrint('[LocalServiceRepo]   - server_id: ${sample.serverId}');
      debugPrint('[LocalServiceRepo]   - name: ${sample.name}');
      debugPrint('[LocalServiceRepo]   - field_type: ${sample.fieldType}');
      debugPrint('[LocalServiceRepo]   - required: ${sample.required}');
      debugPrint(
        '[LocalServiceRepo]   - display_order: ${sample.displayOrder}',
      );
      debugPrint('[LocalServiceRepo]   - description: ${sample.description}');
      debugPrint(
        '[LocalServiceRepo] ------------------------------------------',
      );
    }

    await saveRequiredFields(
      response.requiredFields,
      response.service.serverId,
    );
    debugPrint('[LocalServiceRepo] ✅ Service sync complete!');
    debugPrint(
      '[LocalServiceRepo] 📊 Total records in ${DbConstants.services}: 1',
    );
    debugPrint(
      '[LocalServiceRepo] 📊 Total records in ${DbConstants.requiredFields}: ${response.requiredFields.length}',
    );
  }

  Future<ServiceModel?> getActiveService() async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.services,
      where: 'active = ?',
      whereArgs: [1],
      limit: 1,
    );
    return result.isEmpty ? null : ServiceModel.fromDbMap(result.first);
  }

  Future<List<RequiredFieldModel>> getRequiredFields(String serviceId) async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.requiredFields,
      where: 'service_id = ?',
      whereArgs: [serviceId],
      orderBy: 'display_order ASC',
    );
    return result.map(RequiredFieldModel.fromDbMap).toList();
  }

  Future<List<RequiredFieldModel>> getActiveServiceFields() async {
    final service = await getActiveService();
    if (service == null) return [];
    return getRequiredFields(service.serverId);
  }

  Future<int> _deleteFieldsExcept(
    DatabaseExecutor db, {
    required String serviceId,
    required List<String> keepIds,
  }) {
    final referencedClause =
        'NOT EXISTS ('
        'SELECT 1 FROM ${DbConstants.growerDynamicFields} gdf '
        'WHERE gdf.field_id = ${DbConstants.requiredFields}.server_id'
        ')';
    if (keepIds.isEmpty) {
      return db.rawDelete(
        'DELETE FROM ${DbConstants.requiredFields} '
        'WHERE service_id = ? AND $referencedClause',
        [serviceId],
      );
    }
    final placeholders = List.filled(keepIds.length, '?').join(',');
    return db.rawDelete(
      'DELETE FROM ${DbConstants.requiredFields} '
      'WHERE service_id = ? '
      'AND server_id NOT IN ($placeholders) '
      'AND $referencedClause',
      [serviceId, ...keepIds],
    );
  }

  /// Returns true if the services table has no records
  Future<bool> isEmpty() async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM ${DbConstants.services}',
    );
    final count = Sqflite.firstIntValue(result) ?? 0;
    debugPrint('[LocalServiceRepo] isEmpty check: $count records');
    return count == 0;
  }
}
