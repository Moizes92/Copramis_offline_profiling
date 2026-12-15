import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:copramis_tool/app/core/services/database/database_constants.dart';

/// Keeps attachment-bearing JSON outside Android's CursorWindow. Old inline
/// values are recovered in bounded byte chunks, never by selecting the row.
class CertificationPayloadStore {
  static const chunkBytes = 64 * 1024;
  static const _marker = '__copramis_payload_v1';
  static const _columns = {'payload_json', 'response_json', 'raw_json'};
  // Keep projections explicit. An empty list passed to sqflite.query silently
  // becomes SELECT *, which would load legacy attachment JSON into a cursor.
  static const _tableColumns = <String, List<String>>{
    DbConstants.certificationV2Operations: [
      'id',
      'code',
      'name',
      'registration_type',
      'operation_type',
      'ward_ids_json',
      'raw_json',
      'updated_at',
    ],
    DbConstants.certificationV2ReferenceData: [
      'id',
      'operation_id',
      'kind',
      'payload_json',
    ],
    DbConstants.certificationV2Drafts: [
      'id',
      'client_item_id',
      'operation_id',
      'registration_type',
      'payload_json',
      'status',
      'client_batch_id',
      'error_detail',
      'created_at',
      'updated_at',
    ],
    DbConstants.certificationV2Corrections: [
      'id',
      'operation_id',
      'client_item_id',
      'batch_id',
      'participant_id',
      'raw_json',
      'correction_status',
      'delivered_at',
      'ack_pending',
    ],
    DbConstants.certificationV2Uploads: [
      'id',
      'client_batch_id',
      'operation_id',
      'batch_id',
      'status',
      'response_json',
      'updated_at',
    ],
  };

  Directory directory(Database db) => Directory('${db.path}.payloads');

  Future<String> encode(Database db, String value) async {
    final bytes = utf8.encode(value);
    if (bytes.length <= chunkBytes) return value;
    final digest = sha256.convert(bytes).toString();
    final root = directory(db);
    await root.create(recursive: true);
    final file = File(p.join(root.path, '$digest.json'));
    if (!await file.exists()) {
      final temporary = File('${file.path}.${const Uuid().v4()}.tmp');
      try {
        await temporary.writeAsBytes(bytes, flush: true);
        await _verify(temporary, digest, bytes.length);
        // Content-addressed immutable files make retries and interrupted
        // transactions harmless: orphaned files never replace user data.
        if (!await file.exists()) await temporary.rename(file.path);
      } finally {
        if (await temporary.exists()) await temporary.delete();
      }
    }
    await _verify(file, digest, bytes.length);
    return jsonEncode({
      _marker: {
        'file': '$digest.json',
        'sha256': digest,
        'bytes': bytes.length,
      },
    });
  }

  Future<void> _verify(File file, String digest, int length) async {
    if (await file.length() != length ||
        (await sha256.bind(file.openRead()).first).toString() != digest) {
      throw const FileSystemException(
        'Saved application payload verification failed',
      );
    }
  }

  Future<String> _resolve(Database db, String value) async {
    if (value.length > 2048) return value;
    final decoded = jsonDecode(value);
    if (decoded is! Map ||
        decoded.length != 1 ||
        !decoded.containsKey(_marker)) {
      return value;
    }
    final reference = decoded[_marker];
    if (reference is! Map ||
        reference['sha256'] is! String ||
        reference['bytes'] is! int ||
        reference['file'] != '${reference['sha256']}.json' ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(reference['sha256'] as String)) {
      throw const FormatException('Invalid saved application file reference');
    }
    final file = File(p.join(directory(db).path, reference['file'] as String));
    await _verify(
      file,
      reference['sha256'] as String,
      reference['bytes'] as int,
    );
    return utf8.decode(await file.readAsBytes());
  }

  Future<List<Map<String, dynamic>>> query(
    Database db,
    String table, {
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
    int? limit,
  }) {
    final names = _tableColumns[table];
    if (names == null) {
      throw ArgumentError.value(table, 'table', 'Unsupported payload table');
    }
    final requested = List<String>.of(columns ?? names);
    if (requested.isEmpty || requested.any((name) => !names.contains(name))) {
      throw ArgumentError.value(
        columns,
        'columns',
        'Expected known, nonempty columns',
      );
    }
    final large = requested.where(_columns.contains).toList();
    final metadata = requested
        .where((name) => !_columns.contains(name))
        .toSet();
    if (large.isNotEmpty) metadata.add('id');
    final sql =
        'SELECT ${metadata.join(', ')} FROM $table'
        '${where == null ? '' : ' WHERE $where'}'
        '${orderBy == null ? '' : ' ORDER BY $orderBy'}'
        '${limit == null ? '' : ' LIMIT $limit'}';
    if (large.isEmpty) return db.rawQuery(sql, whereArgs);
    return db.transaction((txn) async {
      final rows = await txn.rawQuery(sql, whereArgs);
      final result = <Map<String, dynamic>>[];
      for (final row in rows) {
        final restored = Map<String, dynamic>.from(row);
        for (final column in large) {
          final lengthRows = await txn.rawQuery(
            'SELECT length(CAST($column AS BLOB)) AS n FROM $table WHERE id = ?',
            [row['id']],
          );
          final length = lengthRows.single['n'] as int?;
          if (length == null) {
            restored[column] = null;
            continue;
          }
          final bytes = BytesBuilder(copy: false);
          for (var offset = 0; offset < length; offset += chunkBytes) {
            final part = await txn.rawQuery(
              'SELECT substr(CAST($column AS BLOB), ?, ?) AS part FROM $table WHERE id = ?',
              [offset + 1, chunkBytes, row['id']],
            );
            bytes.add(part.single['part'] as List<int>);
          }
          final inline = utf8.decode(bytes.takeBytes());
          final value = await _resolve(db, inline);
          if (length > chunkBytes) {
            // If migration cannot allocate storage, keep the inline source and
            // still return its recovered contents. No registration is discarded.
            try {
              final reference = await encode(db, value);
              await txn.update(
                table,
                {column: reference},
                where: 'id = ?',
                whereArgs: [row['id']],
              );
            } on FileSystemException {
              // A later read can retry migration after storage becomes available.
            }
          }
          restored[column] = value;
        }
        result.add({for (final name in requested) name: restored[name]});
      }
      return result;
    });
  }
}
