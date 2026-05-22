import 'package:sqflite/sqflite.dart';
import 'package:flutter/foundation.dart';
import '../../services/database/database.dart';
import '../../models/sync/sync_models.dart';

/// Repository for required documents operations
class LocalDocumentRepository {
  final DatabaseService _db;
  LocalDocumentRepository([DatabaseService? db])
    : _db = db ?? DatabaseService();

  Future<void> saveDocuments(List<RequiredDocumentModel> documents) async {
    debugPrint(
      '[LocalDocumentRepo] Saving ${documents.length} documents to database...',
    );
    final db = await _db.database;
    final batch = db.batch();
    for (final doc in documents) {
      batch.insert(
        DbConstants.requiredDocuments,
        doc.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
    debugPrint('[LocalDocumentRepo] ✅ Saved ${documents.length} documents');
  }

  Future<void> clearAndSaveDocuments(
    List<RequiredDocumentModel> documents,
  ) async {
    debugPrint(
      '[LocalDocumentRepo] ========== CLEAR & SAVE DOCUMENTS ==========',
    );
    debugPrint(
      '[LocalDocumentRepo] 📋 Table: ${DbConstants.requiredDocuments}',
    );
    debugPrint('[LocalDocumentRepo] Clearing existing documents...');
    final db = await _db.database;
    final deleted = await db.delete(DbConstants.requiredDocuments);
    debugPrint('[LocalDocumentRepo] ✅ Deleted $deleted old documents');
    debugPrint(
      '[LocalDocumentRepo] Inserting ${documents.length} new documents...',
    );

    // Show sample of first document
    if (documents.isNotEmpty) {
      final sample = documents.first;
      debugPrint(
        '[LocalDocumentRepo] ------------------------------------------',
      );
      debugPrint('[LocalDocumentRepo] 📊 Sample Document Data (first record):');
      debugPrint('[LocalDocumentRepo]   - server_id: ${sample.serverId}');
      debugPrint('[LocalDocumentRepo]   - name: ${sample.name}');
      debugPrint('[LocalDocumentRepo]   - description: ${sample.description}');
      debugPrint(
        '[LocalDocumentRepo]   - document_type: ${sample.documentType}',
      );
      debugPrint('[LocalDocumentRepo]   - required: ${sample.required}');
      debugPrint(
        '[LocalDocumentRepo]   - accepted_formats: ${sample.acceptedFormats}',
      );
      debugPrint(
        '[LocalDocumentRepo]   - max_file_size_bytes: ${sample.maxFileSizeBytes}',
      );
      debugPrint(
        '[LocalDocumentRepo] ------------------------------------------',
      );
    }

    await saveDocuments(documents);
    debugPrint('[LocalDocumentRepo] ✅ Document sync complete!');
    debugPrint(
      '[LocalDocumentRepo] 📊 Total records in ${DbConstants.requiredDocuments}: ${documents.length}',
    );
  }

  Future<List<RequiredDocumentModel>> getAllDocuments() async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.requiredDocuments,
      orderBy: 'name ASC',
    );
    return result.map(RequiredDocumentModel.fromDbMap).toList();
  }

  Future<List<RequiredDocumentModel>> getDocumentsByType(
    String documentType,
  ) async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.requiredDocuments,
      where: 'document_type = ?',
      whereArgs: [documentType],
      orderBy: 'name ASC',
    );
    return result.map(RequiredDocumentModel.fromDbMap).toList();
  }

  Future<RequiredDocumentModel?> getDocumentById(String serverId) async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.requiredDocuments,
      where: 'server_id = ?',
      whereArgs: [serverId],
      limit: 1,
    );
    return result.isEmpty
        ? null
        : RequiredDocumentModel.fromDbMap(result.first);
  }

  Future<List<RequiredDocumentModel>> getIndividualDocuments() =>
      getDocumentsByType('INDIVIDUAL');

  Future<List<RequiredDocumentModel>> getCompanyDocuments() =>
      getDocumentsByType('COMPANY');

  /// Returns true if the required documents table has no records
  Future<bool> isEmpty() async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM ${DbConstants.requiredDocuments}',
    );
    final count = Sqflite.firstIntValue(result) ?? 0;
    debugPrint('[LocalDocumentRepo] isEmpty check: $count records');
    return count == 0;
  }
}
