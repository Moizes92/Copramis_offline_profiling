import 'package:sqflite/sqflite.dart';
import 'package:flutter/foundation.dart';
import '../../services/database/database.dart';
import '../../models/sync/sync_models.dart';

/// Repository for crops lookup table operations
class LocalCropRepository {
  final DatabaseService _db;
  LocalCropRepository([DatabaseService? db]) : _db = db ?? DatabaseService();

  Future<void> clearAndSaveCrops(List<CropModel> crops) async {
    debugPrint('[LocalCropRepo] ========== CLEAR & SAVE CROPS ==========');
    debugPrint('[LocalCropRepo] 📋 Table: ${DbConstants.crops}');
    final db = await _db.database;
    final deleted = await db.delete(DbConstants.crops);
    debugPrint('[LocalCropRepo] ✅ Deleted $deleted old crops');
    debugPrint('[LocalCropRepo] Inserting ${crops.length} new crops...');

    if (crops.isNotEmpty) {
      final sample = crops.first;
      debugPrint('[LocalCropRepo] 📊 Sample record:');
      debugPrint('[LocalCropRepo]   - server_id: ${sample.serverId}');
      debugPrint('[LocalCropRepo]   - hs_code: ${sample.hsCode}');
      debugPrint('[LocalCropRepo]   - common_name: ${sample.commonName}');
    }

    final batch = db.batch();
    for (final crop in crops) {
      batch.insert(
        DbConstants.crops,
        crop.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
    debugPrint(
      '[LocalCropRepo] ✅ Crops sync complete! Saved ${crops.length} records.',
    );
  }

  Future<List<CropModel>> getAllCrops() async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.crops,
      orderBy: 'common_name ASC',
    );
    return result.map(CropModel.fromDbMap).toList();
  }

  Future<List<CropModel>> searchCrops(String query) async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.crops,
      where: 'common_name LIKE ?',
      whereArgs: ['%$query%'],
      orderBy: 'common_name ASC',
      limit: 50,
    );
    return result.map(CropModel.fromDbMap).toList();
  }

  Future<bool> isEmpty() async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM ${DbConstants.crops}',
    );
    final count = Sqflite.firstIntValue(result) ?? 0;
    return count == 0;
  }
}
