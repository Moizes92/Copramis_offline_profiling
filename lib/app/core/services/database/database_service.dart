import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'database_constants.dart';
import 'database_migrations.dart';

/// Singleton service managing the active account's SQLite database lifecycle.
///
/// A workspace must be activated before any repository can access [database].
/// Each workspace uses a different file, which prevents local records and
/// account-specific reference data from crossing authentication boundaries.
class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();

  factory DatabaseService() => _instance;

  DatabaseService._internal() : _databaseDirectoryOverride = null;

  @visibleForTesting
  DatabaseService.forTesting({required String databaseDirectory})
    : _databaseDirectoryOverride = databaseDirectory;

  final String? _databaseDirectoryOverride;

  Database? _database;
  Future<Database>? _openFuture;
  String? _activeWorkspaceId;

  String? get activeWorkspaceId => _activeWorkspaceId;
  bool get hasActiveWorkspace => _activeWorkspaceId != null;

  static String databaseNameForWorkspace(String workspaceId) =>
      '${DbConstants.scopedDbPrefix}$workspaceId.db';

  static bool isValidWorkspaceId(String value) =>
      RegExp(r'^[a-f0-9]{64}$').hasMatch(value);

  /// Selects the private database used by all local repositories.
  ///
  /// When [migrateLegacyDatabase] is true, the old device-wide database is
  /// imported only if the target workspace does not yet exist. Callers must
  /// only enable this after proving ownership from a saved pre-upgrade token.
  Future<void> activateWorkspace(
    String workspaceId, {
    bool migrateLegacyDatabase = false,
  }) async {
    final normalized = workspaceId.trim().toLowerCase();
    if (!isValidWorkspaceId(normalized)) {
      throw ArgumentError.value(
        workspaceId,
        'workspaceId',
        'Expected a 64-character lowercase SHA-256 identifier',
      );
    }
    if (_activeWorkspaceId == normalized) return;

    await close();
    final directory = await _databaseDirectory();
    await Directory(directory).create(recursive: true);

    if (migrateLegacyDatabase) {
      await _migrateLegacyDatabase(directory, normalized);
    }

    _activeWorkspaceId = normalized;
    debugPrint('[Database] Activated private local workspace');
  }

  Future<void> deactivateWorkspace() async {
    await close();
    _activeWorkspaceId = null;
    debugPrint('[Database] Deactivated local workspace');
  }

  Future<Database> get database async {
    final workspaceId = _activeWorkspaceId;
    if (workspaceId == null) {
      throw StateError(
        'No local account workspace is active. Sign in before accessing offline data.',
      );
    }
    if (_database != null) return _database!;

    _openFuture ??= _initDatabase(workspaceId).then((db) async {
      if (_activeWorkspaceId != workspaceId) {
        await db.close();
        throw StateError(
          'Local account changed while the database was opening',
        );
      }
      _database = db;
      _openFuture = null;
      return db;
    });
    return _openFuture!;
  }

  Future<Database> _initDatabase(String workspaceId) async {
    final directory = await _databaseDirectory();
    await Directory(directory).create(recursive: true);
    final databasePath = join(directory, databaseNameForWorkspace(workspaceId));
    return _openConfiguredDatabase(databasePath);
  }

  Future<Database> _openConfiguredDatabase(String databasePath) {
    return openDatabase(
      databasePath,
      // A headless WorkManager engine must own its own native connection;
      // closing it must never close the foreground engine's database handle.
      singleInstance: false,
      version: DbConstants.dbVersion,
      onCreate: DatabaseMigrations.onCreate,
      onUpgrade: DatabaseMigrations.onUpgrade,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        await db.execute('PRAGMA busy_timeout = 5000');
      },
    );
  }

  Future<String> _databaseDirectory() async =>
      _databaseDirectoryOverride ?? await getDatabasesPath();

  Future<void> _migrateLegacyDatabase(
    String directory,
    String workspaceId,
  ) async {
    final legacyPath = join(directory, DbConstants.dbName);
    final targetPath = join(directory, databaseNameForWorkspace(workspaceId));
    final legacyFile = File(legacyPath);
    if (await File(targetPath).exists() || !await legacyFile.exists()) return;

    // Opening and closing checkpoints any WAL data and applies pending schema
    // migrations before the file is assigned to the verified account.
    final legacyDatabase = await _openConfiguredDatabase(legacyPath);
    await legacyDatabase.close();

    try {
      await legacyFile.rename(targetPath);
      debugPrint('[Database] Assigned legacy offline data to saved account');
    } on FileSystemException {
      // Some platforms can reject rename even within the database directory.
      // Copy through a temporary path so a partial target is never opened.
      final importingPath = '$targetPath.importing';
      final importingFile = File(importingPath);
      if (await importingFile.exists()) await importingFile.delete();
      try {
        await legacyFile.copy(importingPath);
        await importingFile.rename(targetPath);
        debugPrint(
          '[Database] Copied legacy offline data to saved account; legacy backup retained',
        );
      } catch (_) {
        if (await importingFile.exists()) await importingFile.delete();
        rethrow;
      }
    }
  }

  Future<void> close() async {
    final opening = _openFuture;
    if (opening != null) {
      try {
        final database = await opening;
        if (database.isOpen) await database.close();
      } catch (_) {
        // A failed open has no live connection to close.
      }
    } else if (_database?.isOpen ?? false) {
      await _database!.close();
    }
    _database = null;
    _openFuture = null;
  }

  /// Get active workspace database file size in bytes.
  Future<int> getDatabaseSize() async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        'SELECT page_count * page_size as size FROM pragma_page_count(), pragma_page_size()',
      );
      return result.first['size'] as int? ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Get active workspace record counts by sync status.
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

  /// Delete synced records only from the active account workspace.
  Future<int> purgeSyncedRecords() async {
    final db = await database;
    return db.delete(
      DbConstants.growerRegistrations,
      where: 'sync_status = ?',
      whereArgs: [SyncStatus.synced],
    );
  }
}
