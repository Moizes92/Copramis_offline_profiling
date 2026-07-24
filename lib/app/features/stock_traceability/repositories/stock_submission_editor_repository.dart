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

  Future<int> _update(dynamic txn, int id, Map<String, Object?> values) async {
    await txn.update(
      DbConstants.stockEventSubmissions,
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
    return id;
  }
}
