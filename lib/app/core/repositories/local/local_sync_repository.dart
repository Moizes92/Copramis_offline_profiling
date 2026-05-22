import 'package:sqflite/sqflite.dart';
import '../../services/database/database.dart';
import '../../models/sync/sync_models.dart';

/// Repository for sync metadata operations
class LocalSyncRepository {
  final DatabaseService _db;
  LocalSyncRepository([DatabaseService? db]) : _db = db ?? DatabaseService();

  Future<void> saveSyncStatus(
    SyncStatusModel status,
    String certificateId,
  ) async {
    final db = await _db.database;
    await db.insert(
      DbConstants.syncMetadata,
      status.toDbMap(certificateId),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> getSyncMetadata(String certificateId) async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.syncMetadata,
      where: 'certificate_id = ?',
      whereArgs: [certificateId],
      limit: 1,
    );
    return result.isEmpty ? null : result.first;
  }

  Future<void> updateLastSync(String certificateId, String syncType) async {
    final db = await _db.database;
    final column = switch (syncType) {
      'LOCATIONS' => 'last_location_sync',
      'DOCUMENTS' => 'last_document_sync',
      'SERVICES' => 'last_service_sync',
      _ => 'last_sync_date',
    };
    await db.update(
      DbConstants.syncMetadata,
      {
        column: DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'certificate_id = ?',
      whereArgs: [certificateId],
    );
  }
}
