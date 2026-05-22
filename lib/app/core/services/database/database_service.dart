import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'database_constants.dart';
import 'database_migrations.dart';

/// Singleton service managing SQLite database lifecycle
class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  Database? _database;
  // Caches the in-flight Future so concurrent callers all await the same
  // openDatabase call instead of each spawning a separate one.
  Future<Database>? _openFuture;

  Future<Database> get database async {
    if (_database != null) return _database!;
    // The ??= assignment is synchronous (no await before it), so concurrent
    // async callers that arrive while the DB is opening all share one Future.
    _openFuture ??= _initDatabase().then((db) {
      _database = db;
      _openFuture = null;
      return db;
    });
    return _openFuture!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, DbConstants.dbName);

    return await openDatabase(
      path,
      version: DbConstants.dbVersion,
      onCreate: DatabaseMigrations.onCreate,
      onUpgrade: DatabaseMigrations.onUpgrade,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  /// Get database file size in bytes
  Future<int> getDatabaseSize() async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        "SELECT page_count * page_size as size FROM pragma_page_count(), pragma_page_size()",
      );
      return result.first['size'] as int? ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Get record counts by sync status
  Future<Map<String, int>> getRecordCounts() async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT sync_status, COUNT(*) as count 
      FROM ${DbConstants.growerRegistrations} 
      GROUP BY sync_status
    ''');

    return {
      for (final row in result)
        row['sync_status'] as String: row['count'] as int,
    };
  }

  /// Delete synced records (manual purge)
  Future<int> purgeSyncedRecords() async {
    final db = await database;
    return await db.delete(
      DbConstants.growerRegistrations,
      where: 'sync_status = ?',
      whereArgs: [SyncStatus.synced],
    );
  }
}
