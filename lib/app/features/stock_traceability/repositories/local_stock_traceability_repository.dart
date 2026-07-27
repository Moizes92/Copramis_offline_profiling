import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/database/database.dart';
import '../models/stock_models.dart';

class LocalStockTraceabilityRepository {
  LocalStockTraceabilityRepository([DatabaseService? db])
    : _db = db ?? DatabaseService();

  final DatabaseService _db;
  static const _uuid = Uuid();

  Future<void> saveOfflineConfig(List<Map<String, dynamic>> categories) async {
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();
    final incomingEventCount = categories.fold<int>(
      0,
      (sum, category) => sum + ((category['events'] as List?)?.length ?? 0),
    );

    debugPrint('[LocalStockRepo] Saving offline config to SQLite');
    debugPrint(
      '[LocalStockRepo] Incoming config: ${categories.length} categories, $incomingEventCount events',
    );

    await db.transaction((txn) async {
      await txn.delete(DbConstants.stockFormFields);
      await txn.delete(DbConstants.stockFormConfigs);
      await txn.delete(DbConstants.stockOperationMethods);
      await txn.delete(DbConstants.stockActivities);
      // Keep event/category rows so existing submissions retain their labels
      // even if the server removes an event from the latest offline config.

      for (
        var categoryIndex = 0;
        categoryIndex < categories.length;
        categoryIndex++
      ) {
        final categoryJson = categories[categoryIndex];
        final category = StockCategory.fromJson(categoryJson);
        if (category.category.isEmpty) continue;

        await txn.insert(
          DbConstants.stockEventCategories,
          {
            'category': category.category,
            'category_name': category.categoryName.isEmpty
                ? _humanizeCategory(category.category)
                : category.categoryName,
            'description': category.description,
            'display_order': categoryIndex,
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        final events = (categoryJson['events'] as List?) ?? const [];
        for (final eventEntry in events.whereType<Map<String, dynamic>>()) {
          final event = StockEventType.fromJson(eventEntry);
          if (event.id.isEmpty || event.eventCode.isEmpty) continue;

          await txn.insert(
            DbConstants.stockEventTypes,
            {
              'id': event.id,
              'event_code': event.eventCode,
              'event_name': event.eventName,
              'description': event.description,
              'category': category.category,
              'updated_at': now,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );

          final activities = (eventEntry['activities'] as List?) ?? const [];
          for (final activityEntry
              in activities.whereType<Map<String, dynamic>>()) {
            final activity = StockActivity.fromJson(activityEntry);
            if (activity.id.isEmpty) continue;

            await txn.insert(
              DbConstants.stockActivities,
              {
                'id': activity.id,
                'event_type_id': event.id,
                'activity_name': activity.activityName,
                'description': activity.description,
                'updated_at': now,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );

            for (final method in activity.methods) {
              if (method.id.isEmpty) continue;
              await txn.insert(
                DbConstants.stockOperationMethods,
                {
                  'id': method.id,
                  'activity_id': activity.id,
                  'method_name': method.methodName,
                  'description': method.description,
                  'updated_at': now,
                },
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          }

          final forms = (eventEntry['forms'] as List?) ?? const [];
          for (final formEntry in forms.whereType<Map<String, dynamic>>()) {
            final form = StockFormConfig.fromJson(formEntry);
            await txn.insert(
              DbConstants.stockFormConfigs,
              {
                'event_type_id': event.id,
                'form_no': form.formNo,
                'name': form.name,
                'crop_id': form.cropId,
                'raw_json': jsonEncode(formEntry),
                'updated_at': now,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );

            for (
              var fieldIndex = 0;
              fieldIndex < form.fields.length;
              fieldIndex++
            ) {
              final field = form.fields[fieldIndex];
              if (field.name.isEmpty) continue;
              await txn.insert(
                DbConstants.stockFormFields,
                {
                  'event_type_id': event.id,
                  'form_no': form.formNo,
                  'name': field.name,
                  'label': field.label,
                  'field_type': field.type,
                  'required': field.required ? 1 : 0,
                  'options_json': _encodeNullable(field.options),
                  'validation_json': _encodeNullable(field.validation),
                  'display_order': fieldIndex,
                },
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          }
        }
      }
    });

    debugPrint('[LocalStockRepo] Offline config saved successfully');
  }

  Future<void> saveBbtGrowers(List<Map<String, dynamic>> growers) async {
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      await txn.delete(DbConstants.stockBbtGrowers);

      for (final grower in growers) {
        final id = grower['id']?.toString();
        if (id == null || id.isEmpty) continue;

        final farms = grower['farm'] ?? grower['farms'] ?? const [];
        await txn.insert(
          DbConstants.stockBbtGrowers,
          {
            'id': id,
            'grower_name': grower['growerName']?.toString(),
            'email': grower['email']?.toString(),
            'phone': grower['phone']?.toString(),
            'certificate_id': grower['certificateId']?.toString(),
            'certificate_status': grower['certificateStatus']?.toString(),
            'farms_json': jsonEncode(farms),
            'raw_json': jsonEncode(grower),
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<Map<String, dynamic>>> getBbtGrowers() async {
    final db = await _db.database;
    final rows = await db.query(
      DbConstants.stockBbtGrowers,
      orderBy: 'grower_name ASC',
    );
    return rows.map((row) {
      return {
        'id': row['id'],
        'growerName': row['grower_name'],
        'email': row['email'],
        'phone': row['phone'],
        'certificateId': row['certificate_id'],
        'certificateStatus': row['certificate_status'],
        'farm': _decodeJsonList(row['farms_json']),
        'raw': _decodeMap(row['raw_json']),
      }..removeWhere((key, value) => value == null);
    }).toList();
  }

  Future<List<StockCategory>> getCategories() async {
    final db = await _db.database;
    final rows = await db.rawQuery('''
      SELECT c.*,
        (SELECT COUNT(*) FROM ${DbConstants.stockEventTypes} e
         WHERE e.category = c.category) AS event_count
      FROM ${DbConstants.stockEventCategories} c
      ORDER BY c.display_order ASC, c.category_name ASC
    ''');
    return rows.map(StockCategory.fromDb).toList();
  }

  Future<List<StockEventType>> getEventsByCategory(String category) async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      '''
      SELECT e.*,
        (SELECT COUNT(*) FROM ${DbConstants.stockActivities} a
         WHERE a.event_type_id = e.id) AS activity_count,
        (SELECT COUNT(*) FROM ${DbConstants.stockFormConfigs} f
         WHERE f.event_type_id = e.id) AS form_count,
        (SELECT COUNT(*) FROM ${DbConstants.stockEventSubmissions} s
         WHERE s.event_type_id = e.id) AS total_submissions,
        (SELECT COUNT(*) FROM ${DbConstants.stockEventSubmissions} s
         WHERE s.event_type_id = e.id
           AND s.sync_status IN ('${SyncStatus.pending}', '${SyncStatus.syncing}')) AS pending_count,
        (SELECT COUNT(*) FROM ${DbConstants.stockEventSubmissions} s
         WHERE s.event_type_id = e.id
           AND s.sync_status = '${SyncStatus.synced}') AS synced_count,
        (SELECT COUNT(*) FROM ${DbConstants.stockEventSubmissions} s
         WHERE s.event_type_id = e.id
           AND s.sync_status = '${SyncStatus.error}') AS failed_count,
        (SELECT MAX(s.created_at) FROM ${DbConstants.stockEventSubmissions} s
         WHERE s.event_type_id = e.id) AS last_filled_at
      FROM ${DbConstants.stockEventTypes} e
      WHERE e.category = ?
      ORDER BY CASE e.event_code
        WHEN 'LP' THEN 1
        WHEN 'CP' THEN 2
        WHEN 'TG' THEN 3
        WHEN 'IW' THEN 4
        WHEN 'PD' THEN 5
        WHEN 'PT' THEN 6
        WHEN 'FPM' THEN 7
        WHEN 'GMCS' THEN 8
        WHEN 'FA' THEN 9
        WHEN 'CM' THEN 1
        WHEN 'HT' THEN 2
        WHEN 'AT' THEN 3
        WHEN 'FSG' THEN 4
        WHEN 'IC' THEN 5
        WHEN 'TFS' THEN 6
        WHEN 'HQ' THEN 7
        WHEN 'TP' THEN 8
        WHEN 'CL' THEN 1
        WHEN 'SGP' THEN 2
        WHEN 'DC' THEN 3
        WHEN 'ST' THEN 4
        WHEN 'PN' THEN 5
        WHEN 'QC' THEN 6
        WHEN 'MP' THEN 7
        WHEN 'RK' THEN 8
        ELSE 999
      END ASC,
      e.event_name ASC
    ''',
      [category],
    );
    return rows.map(StockEventType.fromDb).toList();
  }

  Future<StockEventType?> getEventById(String eventTypeId) async {
    final db = await _db.database;
    final rows = await db.query(
      DbConstants.stockEventTypes,
      where: 'id = ?',
      whereArgs: [eventTypeId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return StockEventType.fromDb(rows.first);
  }

  Future<List<StockActivity>> getActivitiesForEvent(String eventTypeId) async {
    final db = await _db.database;
    final activityRows = await db.query(
      DbConstants.stockActivities,
      where: 'event_type_id = ?',
      whereArgs: [eventTypeId],
      orderBy: 'activity_name ASC',
    );
    final methodRows = await db.query(DbConstants.stockOperationMethods);
    final methodsByActivity = <String, List<StockOperationMethod>>{};
    for (final row in methodRows) {
      final method = StockOperationMethod.fromDb(row);
      methodsByActivity.putIfAbsent(method.activityTypeId ?? '', () => []);
      methodsByActivity[method.activityTypeId ?? '']!.add(method);
    }

    return activityRows
        .map(
          (row) => StockActivity.fromDb(
            row,
            methodsByActivity[row['id']] ?? const [],
          ),
        )
        .toList();
  }

  Future<List<StockFormConfig>> getFormsForEvent(String eventTypeId) async {
    final db = await _db.database;
    final formRows = await db.query(
      DbConstants.stockFormConfigs,
      where: 'event_type_id = ?',
      whereArgs: [eventTypeId],
      orderBy: 'form_no ASC',
    );
    final fieldRows = await db.query(
      DbConstants.stockFormFields,
      where: 'event_type_id = ?',
      whereArgs: [eventTypeId],
      orderBy: 'form_no ASC, display_order ASC',
    );
    final fieldsByForm = <int, List<StockFormField>>{};
    for (final row in fieldRows) {
      final field = StockFormField.fromDb(row);
      fieldsByForm.putIfAbsent(field.formNo, () => []);
      fieldsByForm[field.formNo]!.add(field);
    }

    return formRows.map((row) {
      final formNo = row['form_no'] as int? ?? 1;
      return StockFormConfig(
        formNo: formNo,
        name: row['name'] as String? ?? 'Event Form',
        cropId: row['crop_id'] as String?,
        fields: fieldsByForm[formNo] ?? const [],
      );
    }).toList();
  }

  Future<List<StockSubmissionSummary>> getRecentSubmissions({
    int limit = 20,
  }) async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      '''
      SELECT s.*, e.event_name, e.category, g.grower_name
      FROM ${DbConstants.stockEventSubmissions} s
      LEFT JOIN ${DbConstants.stockEventTypes} e ON e.id = s.event_type_id
      LEFT JOIN ${DbConstants.stockBbtGrowers} g ON g.id = s.grower_id
      ORDER BY s.created_at DESC
      LIMIT ?
    ''',
      [limit],
    );
    return rows.map(StockSubmissionSummary.fromDb).toList();
  }

  Future<List<StockSubmissionSummary>> getSubmissionsForEvent(
    String eventTypeId,
  ) async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      '''
      SELECT s.*, e.event_name, e.category, g.grower_name
      FROM ${DbConstants.stockEventSubmissions} s
      LEFT JOIN ${DbConstants.stockEventTypes} e ON e.id = s.event_type_id
      LEFT JOIN ${DbConstants.stockBbtGrowers} g ON g.id = s.grower_id
      WHERE s.event_type_id = ?
      ORDER BY s.created_at DESC
    ''',
      [eventTypeId],
    );
    return rows.map(StockSubmissionSummary.fromDb).toList();
  }

  Future<StockCounts> getCounts() async {
    final db = await _db.database;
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
      final status = row['sync_status'] as String? ?? '';
      total += count;
      if (status == SyncStatus.synced) {
        synced += count;
      } else if (status == SyncStatus.error) {
        failed += count;
      } else {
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

  Future<int> purgeSyncedSubmissions() async {
    final db = await _db.database;
    return db.delete(
      DbConstants.stockEventSubmissions,
      where: 'sync_status = ?',
      whereArgs: [SyncStatus.synced],
    );
  }

  Future<int> saveSubmission(StockSubmissionDraft draft) async {
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();
    final submissionUuid = _uuid.v4();

    debugPrint('[LocalStockRepo] Saving stock submission offline');
    debugPrint(
      '[LocalStockRepo] Event=${draft.eventCode}, traceCode=${draft.traceCode}, date=${draft.eventDate}',
    );

    return db.transaction((txn) async {
      final submissionId = await txn.insert(DbConstants.stockEventSubmissions, {
        'submission_id': submissionUuid,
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
        'sync_status': SyncStatus.pending,
        'created_at': now,
        'updated_at': now,
      });

      debugPrint(
        '[LocalStockRepo] Created local stock submission row id=$submissionId uuid=$submissionUuid',
      );

      for (final activity in draft.activities) {
        await txn.insert(DbConstants.stockSubmissionActivities, {
          'submission_local_id': submissionId,
          'activity_ids_json': jsonEncode(activity.activityIds),
          'operation_method_ids_json': jsonEncode(activity.operationMethodIds),
          'activity_date': activity.activityDate,
          'labourers_count': activity.labourersCount,
          'professional_id': activity.professionalId,
          'professional_name': activity.professionalName,
          'created_at': now,
        });
      }

      for (final entry in draft.formDataByNo.entries) {
        await txn.insert(DbConstants.stockSubmissionForms, {
          'submission_local_id': submissionId,
          'form_no': entry.key,
          'form_data_json': jsonEncode(entry.value),
          'created_at': now,
        });
      }

      return submissionId;
    });
  }

  Future<void> resetStuckSyncingToPending() async {
    final db = await _db.database;
    await db.update(
      DbConstants.stockEventSubmissions,
      {
        'sync_status': SyncStatus.pending,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'sync_status = ?',
      whereArgs: [SyncStatus.syncing],
    );
  }

  Future<List<Map<String, dynamic>>> getPendingPayloadRows() async {
    final db = await _db.database;
    return db.query(
      DbConstants.stockEventSubmissions,
      where: 'sync_status IN (?, ?)',
      whereArgs: [SyncStatus.pending, SyncStatus.error],
      orderBy: 'created_at ASC',
    );
  }

  Future<Map<String, dynamic>> buildPayloadForSubmission(int localId) async {
    final db = await _db.database;
    final rows = await db.query(
      DbConstants.stockEventSubmissions,
      where: 'id = ?',
      whereArgs: [localId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw StateError('Stock submission $localId was not found');
    }
    final submission = rows.first;
    final activityRows = await db.query(
      DbConstants.stockSubmissionActivities,
      where: 'submission_local_id = ?',
      whereArgs: [localId],
    );
    final formRows = await db.query(
      DbConstants.stockSubmissionForms,
      where: 'submission_local_id = ?',
      whereArgs: [localId],
      orderBy: 'form_no ASC',
    );

    final activities = <Map<String, dynamic>>[];
    for (final row in activityRows) {
      final activityIds = _decodeStringList(row['activity_ids_json']);
      final methodIds = _decodeStringList(row['operation_method_ids_json']);
      if (activityIds.isEmpty) continue;
      for (final methodId in methodIds) {
        activities.add({
          'activityTypeId': activityIds.first,
          'operationMethodId': methodId,
        });
      }
    }

    final eventRows = await db.query(
      DbConstants.stockEventTypes,
      columns: ['event_name'],
      where: 'id = ?',
      whereArgs: [submission['event_type_id']],
      limit: 1,
    );
    final eventName = eventRows.isEmpty
        ? null
        : eventRows.first['event_name']?.toString();

    final forms = formRows.map((row) {
      return {
        'formNo': row['form_no'],
        'formData': _decodeMap(row['form_data_json']),
      };
    }).toList();

    final payload =
        {
          'submissionId': submission['submission_id'],
          'eventCode': submission['event_code'],
          'eventName': eventName,
          'traceabilityMasterId': submission['traceability_master_id'],
          'traceCode': submission['trace_code'],
          'eventDate': submission['event_date'],
          'notes': submission['notes'],
          'growerId': submission['grower_id'],
          'farmId': submission['farm_id'],
          'cropId': submission['crop_id'],
          'latitude': submission['latitude'],
          'longitude': submission['longitude'],
          'geoLocation': submission['geo_location'],
          'photoUrl': submission['photo_url'],
          'activities': activities,
          'forms': forms,
        }..removeWhere((key, value) {
          if (value == null) return true;
          if (value is List && value.isEmpty) return true;
          return false;
        });
    debugPrint(
      '[LocalStockRepo] Built payload for localId=$localId submissionId=${payload['submissionId']}',
    );
    return payload;
  }

  Future<void> updateSyncStatus(
    int localId,
    String status, {
    String? serverCropEventId,
    String? error,
  }) async {
    final db = await _db.database;
    debugPrint(
      '[LocalStockRepo] Updating stock submission $localId to $status'
      '${serverCropEventId != null ? ' serverId=$serverCropEventId' : ''}'
      '${error != null ? ' error=$error' : ''}',
    );
    await db.update(
      DbConstants.stockEventSubmissions,
      {
        'sync_status': status,
        'server_crop_event_id': serverCropEventId,
        'error_message': error,
        'updated_at': DateTime.now().toIso8601String(),
      }..removeWhere((key, value) => value == null),
      where: 'id = ?',
      whereArgs: [localId],
    );
  }

  Future<bool> hasConfig() async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM ${DbConstants.stockEventTypes}',
    );
    return (result.first['count'] as int? ?? 0) > 0;
  }

  String? _encodeNullable(dynamic value) {
    if (value == null) return null;
    return jsonEncode(value);
  }

  List<String> _decodeStringList(Object? value) {
    if (value is! String || value.isEmpty) return const [];
    try {
      final decoded = jsonDecode(value);
      if (decoded is List) {
        return decoded.map((item) => item.toString()).toList();
      }
    } catch (_) {}
    return const [];
  }

  List<dynamic> _decodeJsonList(Object? value) {
    if (value is! String || value.isEmpty) return const [];
    try {
      final decoded = jsonDecode(value);
      if (decoded is List) return decoded;
    } catch (_) {}
    return const [];
  }

  Map<String, dynamic> _decodeMap(Object? value) {
    if (value is! String || value.isEmpty) return const {};
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return const {};
  }

  String _humanizeCategory(String category) {
    return category
        .split('_')
        .map((part) {
          if (part.isEmpty) return part;
          return '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}';
        })
        .join(' ');
  }
}
