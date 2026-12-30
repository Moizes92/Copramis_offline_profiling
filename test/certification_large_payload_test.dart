import 'dart:convert';
import 'dart:io';
import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/services/database/database_constants.dart';
import 'package:copramis_tool/app/core/services/database/database_service.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_payload_store.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_upload_queue.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_upload_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  late DatabaseService service;
  late CertificationV2LocalRepository local;
  late Database db;
  final large = {
    'name': 'Mkulima 🌴 中文',
    'documentBase64': List.filled(5 * 1024 * 1024, 'a').join(),
    'boundary': [
      {'latitude': -6.2, 'longitude': 35.1},
    ],
    'cropIds': ['one', 'two'],
  };
  final json = jsonEncode(large);
  final store = CertificationPayloadStore();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    temp = await Directory.systemTemp.createTemp(
      'copramis_large_payload_test_',
    );
    service = DatabaseService.forTesting(databaseDirectory: temp.path);
    await service.activateWorkspace(List.filled(64, 'a').join());
    local = CertificationV2LocalRepository(database: service);
    db = await service.database;
  });
  tearDown(() async {
    await service.deactivateWorkspace();
    await temp.delete(recursive: true);
  });
  Future<void> inlineDraft({String id = 'draft', String op = 'op'}) =>
      db.insert(DbConstants.certificationV2Drafts, {
        'client_item_id': id,
        'operation_id': op,
        'registration_type': 'PRODUCER',
        'status': 'READY_TO_SYNC',
        'payload_json': json,
      });
  Map<String, dynamic> body() => {
    'clientBatchId': 'original-batch',
    'operationId': 'op',
    'items': [
      {'clientItemId': 'draft', 'sequenceNo': 1, 'producer': large},
    ],
  };
  Future<void> inlineUpload({String op = 'op'}) =>
      db.insert(DbConstants.certificationV2Uploads, {
        'client_batch_id': 'original-batch',
        'operation_id': op,
        'status': 'UNCONFIRMED',
        'response_json': jsonEncode({
          '_request': body(),
          '_registrationType': 'PRODUCER',
        }),
      });

  test('invalid projections fail before executing any SQL', () {
    final recorded = _RecordedDatabase(db);
    for (final columns in <List<String>>[
      [],
      ['*'],
      ['unknown_column'],
    ]) {
      expect(
        () => store.query(
          recorded,
          DbConstants.certificationV2Uploads,
          columns: columns,
        ),
        throwsArgumentError,
      );
    }
    expect(() => store.query(recorded, 'unknown_table'), throwsArgumentError);
    expect(recorded.statements, isEmpty);
  });

  for (final specificBatch in [false, true]) {
    test(
      'legacy upload SQL stays bounded for ${specificBatch ? 'batch lookup' : 'pending uploads'}',
      () async {
        await inlineUpload();
        if (!specificBatch) {
          for (var index = 1; index < 3; index++) {
            await db.insert(DbConstants.certificationV2Uploads, {
              'client_batch_id': 'other-$index',
              'operation_id': 'op',
              'status': 'UNCONFIRMED',
              'response_json': jsonEncode({'_request': body()}),
            });
          }
        }
        final recorded = _RecordedDatabase(db);
        final rows = await store.query(
          recorded,
          DbConstants.certificationV2Uploads,
          where: specificBatch
              ? 'operation_id = ? AND client_batch_id = ?'
              : 'status IN (?)',
          whereArgs: specificBatch ? ['op', 'original-batch'] : ['UNCONFIRMED'],
          orderBy: specificBatch ? 'id DESC' : null,
        );
        expect(rows, hasLength(specificBatch ? 1 : 3));
        for (final row in rows) {
          expect(
            jsonDecode(row['response_json'] as String)['_request'],
            body(),
          );
        }
        expect(recorded.statements, isNotEmpty);
        for (final sql in recorded.statements) {
          expect(sql, isNot(matches(r'SELECT\s+\*')));
          expect(sql, isNot(contains('PRAGMA')));
          expect(sql, isNot(matches(r'SELECT\s+response_json\b')));
        }
        expect(
          recorded.statements.any(
            (sql) => sql.contains('substr(CAST(response_json AS BLOB), ?, ?)'),
          ),
          isTrue,
        );
      },
    );
  }

  test(
    'payload-only and metadata-only projections return requested columns',
    () async {
      await inlineUpload();
      final payload = await store.query(
        db,
        DbConstants.certificationV2Uploads,
        columns: ['response_json'],
      );
      expect(payload.single.keys, ['response_json']);
      expect(
        jsonDecode(payload.single['response_json'] as String)['_request'],
        body(),
      );
      final metadata = await store.query(
        db,
        DbConstants.certificationV2Uploads,
        columns: ['status'],
      );
      expect(metadata.single, {'status': 'UNCONFIRMED'});
    },
  );

  test(
    'new large drafts use small database references and preserve every field',
    () async {
      await local.saveDraft(
        operationId: 'op',
        registrationType: 'PRODUCER',
        payload: large,
        clientItemId: 'draft',
      );
      final raw =
          (await db.query(
                DbConstants.certificationV2Drafts,
              )).single['payload_json']
              as String;
      expect(utf8.encode(raw).length, lessThan(1024));
      expect((await local.loadDrafts()).single['payload_json'], json);
      expect((await local.loadDrafts()).single['payload'], large);
    },
  );
  test(
    'existing oversized draft recovers without schema reset and survives reopen',
    () async {
      await inlineDraft();
      expect((await local.loadDrafts()).single['payload_json'], json);
      final raw =
          (await db.query(
                DbConstants.certificationV2Drafts,
              )).single['payload_json']
              as String;
      expect(raw.length, lessThan(1024));
      await service.close();
      expect((await local.loadDrafts()).single['payload'], large);
    },
  );
  test('manual push count never reads or migrates attachment JSON', () async {
    await inlineDraft();
    expect(await local.readyDraftCount(operationId: 'op'), 1);
    expect(await store.directory(db).exists(), isFalse);
  });
  test(
    'original oversized upload and full immutable request recover unchanged',
    () async {
      await inlineDraft();
      await inlineUpload();
      final pending = await local.pendingUploads(operationId: 'op');
      expect(
        jsonDecode(pending.single['response_json'] as String)['_request'],
        body(),
      );
      final raw =
          (await db.query(
                DbConstants.certificationV2Uploads,
              )).single['response_json']
              as String;
      expect(raw.length, lessThan(1024));
      await local.saveUpload(
        clientBatchId: 'original-batch',
        operationId: 'op',
        batchId: 'server-batch',
        status: 'RECEIVED',
        response: {'id': 'server-batch', 'status': 'RECEIVED', 'items': []},
      );
      final saved = await local.uploadForDraft(
        operationId: 'op',
        clientItemId: 'draft',
      );
      expect(jsonDecode(saved!['response_json'] as String)['_request'], body());
    },
  );
  test(
    'selected operation never loads another operation oversized upload',
    () async {
      await inlineUpload(op: 'other');
      expect(await local.pendingUploads(operationId: 'op'), isEmpty);
      expect(await store.directory(db).exists(), isFalse);
    },
  );
  test(
    'unavailable migration directory leaves original inline content recoverable',
    () async {
      await inlineDraft();
      await File(
        store.directory(db).path,
      ).writeAsString('simulate unavailable directory');
      expect((await local.loadDrafts()).single['payload_json'], json);
      final raw = (await db.query(
        DbConstants.certificationV2Drafts,
      )).single['payload_json'];
      expect(raw, json);
      await File(store.directory(db).path).delete();
      expect((await local.loadDrafts()).single['payload_json'], json);
    },
  );
  test(
    'failed new payload write does not replace the existing registration',
    () async {
      await local.saveDraft(
        operationId: 'op',
        registrationType: 'PRODUCER',
        payload: {'name': 'original'},
        clientItemId: 'draft',
      );
      await File(store.directory(db).path).writeAsString('unavailable');
      await expectLater(
        local.saveDraft(
          operationId: 'op',
          registrationType: 'PRODUCER',
          payload: large,
          clientItemId: 'draft',
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect((await local.loadDrafts()).single['payload'], {
        'name': 'original',
      });
    },
  );
  test(
    'corrupt private payload is reported rather than returned as an empty registration',
    () async {
      await local.saveDraft(
        operationId: 'op',
        registrationType: 'PRODUCER',
        payload: large,
        clientItemId: 'draft',
      );
      final file = (await store.directory(db).list().toList())
          .whereType<File>()
          .single;
      await file.writeAsString('damaged');
      await expectLater(
        local.loadDrafts(),
        throwsA(isA<FileSystemException>()),
      );
      expect((await db.query(DbConstants.certificationV2Drafts)).length, 1);
    },
  );
  test(
    'interruption after file verification rolls back migration and safely resumes',
    () async {
      await inlineDraft();
      await db.execute(
        "CREATE TRIGGER stop_migration BEFORE UPDATE OF payload_json ON certification_v2_drafts BEGIN SELECT RAISE(ABORT, 'simulated interruption'); END",
      );
      await expectLater(local.loadDrafts(), throwsA(isA<DatabaseException>()));
      expect(
        (await db.query(
          DbConstants.certificationV2Drafts,
        )).single['payload_json'],
        json,
      );
      await db.execute('DROP TRIGGER stop_migration');
      expect((await local.loadDrafts()).single['payload_json'], json);
    },
  );

  test(
    'confirmed server receipt survives a local payload save failure without a new POST',
    () async {
      await inlineDraft();
      final failing = _FailingSave(database: service);
      final server = _Server();
      final queue = CertificationV2UploadQueue(
        local: failing,
        upload: server,
        pollAttempts: 0,
      );
      await expectLater(
        queue.pushReadyDrafts(operationId: 'op'),
        throwsA(isA<FileSystemException>()),
      );
      final metadata = (await db.query(
        DbConstants.certificationV2Uploads,
        columns: ['batch_id', 'status'],
      )).single;
      expect(metadata, {'batch_id': 'server-batch', 'status': 'RECEIVED'});
      failing.fail = false;
      await queue.pushReadyDrafts(operationId: 'op');
      expect(server.posts, 1);
      expect((await local.loadDrafts()).single['status'], 'APPLIED');
    },
  );

  test('chunks preserve UTF8 characters across byte boundaries', () async {
    final text = jsonEncode({'text': List.filled(50000, '🌴中文').join()});
    await db.insert(DbConstants.certificationV2Drafts, {
      'client_item_id': 'draft',
      'operation_id': 'op',
      'registration_type': 'PRODUCER',
      'payload_json': text,
    });
    expect((await local.loadDrafts()).single['payload_json'], text);
  });
  test('large reference catalogues also bypass CursorWindow', () async {
    await db.insert(DbConstants.certificationV2ReferenceData, {
      'operation_id': 'op',
      'kind': 'locations',
      'payload_json': json,
    });
    expect(
      await local.loadReferenceData(operationId: 'op', kind: 'locations'),
      large,
    );
  });
  test(
    'same account reopens files and other account cannot see them',
    () async {
      await local.saveDraft(
        operationId: 'op',
        registrationType: 'PRODUCER',
        payload: large,
        clientItemId: 'draft',
      );
      await service.activateWorkspace(List.filled(64, 'b').join());
      expect(await local.loadDrafts(), isEmpty);
      await service.activateWorkspace(List.filled(64, 'a').join());
      expect((await local.loadDrafts()).single['payload'], large);
    },
  );
  test(
    'existing large batch pushes with its original reference and application contents',
    () async {
      await inlineDraft();
      await inlineUpload();
      await local.updateDraftStatus('draft', 'AWAITING_CONFIRMATION');
      final server = _Server();
      final queue = CertificationV2UploadQueue(
        local: local,
        upload: server,
        pollAttempts: 0,
      );
      final result = await queue.pushReadyDrafts(operationId: 'op');
      expect(result.submitted, 1);
      expect(server.received, body());
      expect((await local.loadDrafts()).single['status'], 'APPLIED');
    },
  );

  for (final type in ['PRODUCER', 'WAREHOUSE_OWNER']) {
    test(
      '$type legacy media survives migration, reopen and HTTP encoding',
      () async {
        dotenv.testLoad(
          fileInput:
              'ENVIRONMENT=development\nDEV_BASE_URL=https://example.test',
        );
        EnvironmentConfig.setActiveAuthRealm('backoffice');
        FlutterSecureStorage.setMockInitialValues({
          'access_token': 'test-token',
        });
        addTearDown(() {
          EnvironmentConfig.setActiveAuthRealm('portal');
          dotenv.clean();
        });
        final photoBytes = List<int>.generate(512 * 1024, (i) => i % 256);
        final documentBytes = List<int>.generate(
          3 * 1024 * 1024,
          (i) => (i * 7) % 256,
        );
        final media = {
          'photo': {
            'documentName': 'farmer.jpg',
            'documentMimeType': 'image/jpeg',
            'documentBase64': base64Encode(photoBytes),
          },
          'farms': [
            {
              'documents': [
                {
                  'fileName': 'survey.pdf',
                  'contentType': 'application/pdf',
                  'fileContentBase64': base64Encode(documentBytes),
                },
              ],
            },
          ],
        };
        final original = {
          'clientBatchId': 'original-media-batch',
          'operationId': 'op',
          'items': [
            {'clientItemId': 'draft', 'sequenceNo': 1, 'registration': media},
          ],
        };
        await db.insert(DbConstants.certificationV2Drafts, {
          'client_item_id': 'draft',
          'operation_id': 'op',
          'registration_type': type,
          'status': 'AWAITING_CONFIRMATION',
          'payload_json': jsonEncode(media),
          'client_batch_id': 'original-media-batch',
        });
        await db.insert(DbConstants.certificationV2Uploads, {
          'client_batch_id': 'original-media-batch',
          'operation_id': 'op',
          'status': 'UNCONFIRMED',
          'response_json': jsonEncode({
            '_request': original,
            '_registrationType': type,
          }),
        });
        await local.pendingUploads();
        await service.close();
        var posts = 0;
        final client = MockClient((request) async {
          if (request.method == 'GET') {
            expect(request.url.path, endsWith('/uploads/my-receipt'));
            expect(request.url.queryParameters['operationId'], 'op');
            expect(
              request.url.queryParameters['clientBatchId'],
              'original-media-batch',
            );
            return http.Response(
              '{"status":404,"error":"NotFound","message":"Offline upload receipt not found"}',
              404,
            );
          }
          expect(request.method, 'POST');
          expect(
            request.url.path,
            endsWith(
              type == 'PRODUCER' ? '/uploads/producer' : '/uploads/warehouse',
            ),
          );
          final sent = jsonDecode(request.body) as Map;
          expect(sent, original);
          expect(request.body, isNot(contains('__copramis_payload_v1')));
          final sentMedia = sent['items'][0]['registration'];
          expect(
            base64Decode(sentMedia['photo']['documentBase64']),
            photoBytes,
          );
          expect(
            base64Decode(
              sentMedia['farms'][0]['documents'][0]['fileContentBase64'],
            ),
            documentBytes,
          );
          posts++;
          return http.Response(
            jsonEncode({
              'id': 'server-media',
              'clientBatchId': sent['clientBatchId'],
              'operationId': sent['operationId'],
              'status': 'PROCESSED',
              'items': [
                {'clientItemId': 'draft', 'status': 'APPLIED'},
              ],
            }),
            202,
          );
        });
        addTearDown(client.close);
        final queue = CertificationV2UploadQueue(
          local: local,
          upload: CertificationV2UploadRepository(client: client),
          pollAttempts: 0,
          receiptRetryInterval: Duration.zero,
        );
        await queue.pushReadyDrafts(operationId: 'op');
        expect(posts, 1);
        expect((await local.loadDrafts()).single['status'], 'APPLIED');
      },
    );
  }
}

// Exercise the production reader against real SQLite while recording every
// read. A wildcard or whole-payload query must fail this regression test even
// though desktop SQLite itself does not enforce Android's CursorWindow limit.
class _RecordedDatabase implements Database {
  _RecordedDatabase(this.inner);
  final Database inner;
  final statements = <String>[];
  @override
  String get path => inner.path;
  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction txn) action, {
    bool? exclusive,
  }) => inner.transaction(
    (txn) => action(_RecordedTransaction(txn, statements)),
    exclusive: exclusive,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

class _RecordedTransaction implements Transaction {
  _RecordedTransaction(this.inner, this.statements);
  final Transaction inner;
  final List<String> statements;
  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) {
    statements.add(sql);
    return inner.rawQuery(sql, arguments);
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) => inner.update(
    table,
    values,
    where: where,
    whereArgs: whereArgs,
    conflictAlgorithm: conflictAlgorithm,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

class _Server extends CertificationV2UploadRepository {
  @override
  Future<Map<String, dynamic>?> lookupByClientBatchId(
    String id, {
    String? operationId,
  }) async => null;

  Map<String, dynamic>? received;
  int posts = 0;
  @override
  Future<Map<String, dynamic>> submitProducer(
    Map<String, dynamic> batch,
  ) async {
    received = batch;
    posts++;
    return {
      'id': 'server-batch',
      'clientBatchId': batch['clientBatchId'],
      'operationId': batch['operationId'],
      'status': 'PROCESSED',
      'items': [
        {'clientItemId': 'draft', 'status': 'APPLIED'},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> status(String batchId) async => {
    'id': batchId,
    'clientBatchId': received!['clientBatchId'],
    'operationId': received!['operationId'],
    'status': 'PROCESSED',
    'items': [
      {'clientItemId': 'draft', 'status': 'APPLIED'},
    ],
  };
}

class _FailingSave extends CertificationV2LocalRepository {
  _FailingSave({required super.database});
  bool fail = true;
  @override
  Future<void> saveUpload({
    required String clientBatchId,
    required String operationId,
    required String status,
    String? batchId,
    Map<String, dynamic>? response,
  }) {
    if (fail) throw const FileSystemException('simulated storage failure');
    return super.saveUpload(
      clientBatchId: clientBatchId,
      operationId: operationId,
      status: status,
      batchId: batchId,
      response: response,
    );
  }
}
