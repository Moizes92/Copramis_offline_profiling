import 'dart:convert';

import 'package:copramis_tool/app/core/services/database/database_constants.dart';
import 'package:copramis_tool/app/core/services/database/database_service.dart';
import 'package:copramis_tool/app/features/stock_traceability/models/stock_models.dart';
import 'package:uuid/uuid.dart';

class StockSubmissionEditorRepository {
  StockSubmissionEditorRepository({DatabaseService? database})
    : _database = database ?? DatabaseService();

  final DatabaseService _database;
  final _uuid = const Uuid();

  Future<int> save({
    required StockSubmissionDraft draft,
    required String status,
    int? localId,
  }) async {
    final db = await _database.database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final values = {
        'event_type_id': draft.eventTypeId,
        'event_code': draft.eventCode,
        'traceability_master_id': draft.traceabilityMasterId,
        'trace_code': draft.traceCode,
        'event_date': draft.eventDate,
        'notes': draft.notes,
        'grower_id': draft.growerId,
        'farm_id': draft.farmId,
        'crop_id': draft.cropId,
        'latitude': draft.latitude,
        'longitude': draft.longitude,
        'geo_location': draft.geoLocation,
        'photo_url': draft.photoUrl,
        'photo_path': draft.photoPath,
        'sync_status': status,
        'updated_at': now,
      };
      final id = localId == null
          ? await txn.insert(DbConstants.stockEventSubmissions, {
              ...values,
              'submission_id': _uuid.v4(),
              'created_at': now,
            })
          : await _update(txn, localId, values);
      await txn.delete(
        DbConstants.stockSubmissionActivities,
        where: 'submission_local_id = ?',
        whereArgs: [id],
      );
      await txn.delete(
        DbConstants.stockSubmissionForms,
        where: 'submission_local_id = ?',
        whereArgs: [id],
      );
      for (final activity in draft.activities) {
        await txn.insert(DbConstants.stockSubmissionActivities, {
          'submission_local_id': id,
          'activity_ids_json': jsonEncode(activity.activityIds),
          'operation_method_ids_json': jsonEncode(activity.operationMethodIds),
          'created_at': now,
        });
      }
      for (final form in draft.formDataByNo.entries) {
        await txn.insert(DbConstants.stockSubmissionForms, {
          'submission_local_id': id,
          'form_no': form.key,
          'form_data_json': jsonEncode(form.value),
          'created_at': now,
        });
      }
      return id;
    });
  }

  Future<StockSubmissionDraft?> load(int localId) async {
    final db = await _database.database;
    final rows = await db.query(
      DbConstants.stockEventSubmissions,
      where: 'id = ?',
      whereArgs: [localId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final forms = await db.query(
      DbConstants.stockSubmissionForms,
      where: 'submission_local_id = ?',
      whereArgs: [localId],
    );
    final activities = await db.query(
      DbConstants.stockSubmissionActivities,
      where: 'submission_local_id = ?',
      whereArgs: [localId],
    );
    final row = rows.single;
    return StockSubmissionDraft(
      eventTypeId: row['event_type_id'] as String? ?? '',
      eventCode: row['event_code'] as String? ?? '',
      eventDate: row['event_date'] as String? ?? '',
      traceabilityMasterId: row['traceability_master_id'] as String?,
      traceCode: row['trace_code'] as String?,
      notes: row['notes'] as String?,
      growerId: row['grower_id'] as String?,
      farmId: row['farm_id'] as String?,
      cropId: row['crop_id'] as String?,
      latitude: (row['latitude'] as num?)?.toDouble(),
      longitude: (row['longitude'] as num?)?.toDouble(),
      geoLocation: row['geo_location'] as String?,
      photoUrl: row['photo_url'] as String?,
      photoPath: row['photo_path'] as String?,
      activities: activities.map(_activity).toList(),
      formDataByNo: {
        for (final form in forms) form['form_no'] as int: _form(form),
      },
    );
  }

  Future<StockCounts> getCounts() async {
    final db = await _database.database;
    final rows = await db.rawQuery('''
      SELECT sync_status, COUNT(*) AS count
      FROM ${DbConstants.stockEventSubmissions}
      GROUP BY sync_status
    ''');
    var pending = 0;
    var synced = 0;
    var failed = 0;
    var total = 0;
    for (final row in rows) {
      final count = row['count'] as int? ?? 0;
      total += count;
      switch (row['sync_status']) {
        case SyncStatus.synced:
          synced += count;
        case SyncStatus.error:
          failed += count;
        case SyncStatus.pending:
          pending += count;
      }
    }
    return StockCounts(
      pending: pending,
      synced: synced,
      failed: failed,
      total: total,
    );
  }

  Future<void> discardDraft(int localId) async {
    final db = await _database.database;
    await db.delete(
      DbConstants.stockEventSubmissions,
      where: 'id = ? AND sync_status = ?',
      whereArgs: [localId, SyncStatus.draft],
    );
  }

  Future<int> _update(dynamic txn, int id, Map<String, Object?> values) async {
    await txn.update(
      DbConstants.stockEventSubmissions,
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
    return id;
  }

  StockSubmissionActivityDraft _activity(Map<String, Object?> row) =>
      StockSubmissionActivityDraft(
        activityIds: _strings(row['activity_ids_json']),
        operationMethodIds: _strings(row['operation_method_ids_json']),
      );

  Map<String, dynamic> _form(Map<String, Object?> row) {
    final value = jsonDecode(row['form_data_json'] as String? ?? '{}');
    return value is Map ? Map<String, dynamic>.from(value) : const {};
  }

  List<String> _strings(Object? encoded) {
    final value = jsonDecode(encoded as String? ?? '[]');
    return value is List ? value.map((item) => item.toString()).toList() : [];
  }
}
