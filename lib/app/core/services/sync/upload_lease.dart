import 'dart:async';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../database/database_constants.dart';

class UploadBusyException implements Exception {
  @override
  String toString() => 'Sync is already running. Status will refresh shortly.';
}

/// Coordinates all queue entry points across Flutter engines. The heartbeat
/// keeps live work owned; an abandoned lease expires after process termination.
class UploadLease {
  UploadLease(this.database);

  final Database database;
  static const lifetime = Duration(minutes: 2);
  final String _owner = const Uuid().v4();
  bool _lost = false;

  Future<T> run<T>(Future<T> Function(Future<void> Function()) action) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final acquired = await database.transaction((txn) async {
      await txn.delete(
        DbConstants.uploadLease,
        where: 'expires_at <= ?',
        whereArgs: [now],
      );
      await txn.rawInsert(
        'INSERT OR IGNORE INTO ${DbConstants.uploadLease} '
        '(id, owner, expires_at) VALUES (1, ?, ?)',
        [_owner, now + lifetime.inMilliseconds],
      );
      final rows = await txn.query(DbConstants.uploadLease);
      return rows.single['owner'] == _owner;
    });
    if (!acquired) throw UploadBusyException();
    final timer = Timer.periodic(const Duration(seconds: 20), (_) {
      unawaited(
        check().catchError((Object _) {
          _lost = true;
        }),
      );
    });
    try {
      return await action(check);
    } finally {
      timer.cancel();
      if (database.isOpen) {
        await database.delete(
          DbConstants.uploadLease,
          where: 'owner = ?',
          whereArgs: [_owner],
        );
      }
    }
  }

  /// Fences a resumed worker whose lease expired while Android suspended it.
  Future<void> check() async {
    if (_lost) throw UploadBusyException();
    final now = DateTime.now().millisecondsSinceEpoch;
    final updated = await database.update(
      DbConstants.uploadLease,
      {'expires_at': now + lifetime.inMilliseconds},
      where: 'owner = ? AND expires_at > ?',
      whereArgs: [_owner, now],
    );
    if (updated != 1) {
      _lost = true;
      throw UploadBusyException();
    }
  }
}
