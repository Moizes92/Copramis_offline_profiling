import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:copramis_tool/app/core/services/database/database_service.dart';
import 'package:copramis_tool/app/core/services/database/database_constants.dart';
import 'package:copramis_tool/app/core/services/database/database_migrations.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_upload_queue.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_upload_repository.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_status_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:copramis_tool/app/core/services/sync/upload_lease.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late DatabaseService database;
  late CertificationV2LocalRepository local;
  late _Server server;
  CertificationV2UploadQueue queue({int polls = 1}) =>
      CertificationV2UploadQueue(
        local: local,
        upload: server,
        pollAttempts: polls,
        pollInterval: Duration.zero,
      );

  Future<void> draft(
    String id, {
    String operation = 'op-1',
    String type = 'PRODUCER',
    String status = 'READY_TO_SYNC',
  }) => local.saveDraft(
    operationId: operation,
    registrationType: type,
    clientItemId: id,
    payload: {
      'party': {'legalName': id, 'tinNumber': '123'},
    },
    status: status,
  );
  Future<Map<String, dynamic>> record(String id) async =>
      (await local.loadDrafts()).singleWhere(
        (draft) => draft['client_item_id'] == id,
      );

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'copramis_upload_recovery_',
    );
    database = DatabaseService.forTesting(databaseDirectory: directory.path);
    await database.activateWorkspace(List.filled(64, 'a').join());
    local = CertificationV2LocalRepository(database: database);
    server = _Server();
  });
  tearDown(() async {
    await database.deactivateWorkspace();
    await directory.delete(recursive: true);
  });

  test(
    'manual Push includes corrections and rejects, excluding only drafts and synced records',
    () async {
      for (final status in [
        'READY_TO_SYNC',
        'RETRY',
        'REJECTED',
        'NEEDS_CORRECTION',
      ]) {
        await draft(status, status: status);
      }
      for (final status in ['DRAFT', 'APPLIED', 'NEEDS_REVIEW']) {
        await draft(status, status: status);
      }
      await draft('other-op', operation: 'op-2', status: 'REJECTED');
      expect(await local.readyDraftCount(operationId: 'op-1'), 4);
      server.onPost = (body) async => _response(
        body,
        List.filled((body['items'] as List).length, 'APPLIED'),
      );
      final result = await queue().pushReadyDrafts(operationId: 'op-1');
      expect(result.submitted, 4);
      expect(
        (server.posts.single['items'] as List)
            .map((item) => item['clientItemId'])
            .toSet(),
        {'READY_TO_SYNC', 'RETRY', 'REJECTED', 'NEEDS_CORRECTION'},
      );
      expect((await record('DRAFT'))['status'], 'DRAFT');
      expect((await record('other-op'))['status'], 'REJECTED');
    },
  );

  for (final status in ['PENDING', 'CLASSIFIED', 'FAILED']) {
    test('manual Push includes $status through its existing batch', () async {
      await draft('one');
      server.onPost = (body) async =>
          _response(body, [status], batch: 'RECEIVED');
      await queue(polls: 0).pushReadyDrafts(operationId: 'op-1');
      expect(await local.readyDraftCount(operationId: 'op-1'), 1);
      server.onGet = (_) async => _response(server.posts.single, ['APPLIED']);
      final result = await queue().pushReadyDrafts(operationId: 'op-1');
      expect(result.checked, 1);
      expect(server.posts, hasLength(1));
      expect((await record('one'))['status'], 'APPLIED');
    });
  }

  test(
    'manual status checking covers every legacy item in one accepted batch',
    () async {
      await draft('one');
      await draft('two');
      server.onPost = (body) async =>
          _response(body, ['PENDING', 'PENDING'], batch: 'RECEIVED');
      await queue(polls: 0).pushReadyDrafts(operationId: 'op-1');
      final db = await database.database;
      await db.update(DbConstants.certificationV2Drafts, {
        'client_batch_id': null,
      });
      server.onGet = (_) async => _response(server.posts.single, [
        'PENDING',
        'PENDING',
      ], batch: 'PROCESSING');
      final result = await queue().pushReadyDrafts(operationId: 'op-1');
      expect(result.checked, 2);
      expect(result.blocked, 0);
      expect(server.gets, hasLength(1));
      expect((await record('two'))['error_detail'], 'server explanation');
    },
  );

  test(
    'a failed recovery is not resubmitted in a new batch in the same push',
    () async {
      await draft('one');
      server.onPost = (_) async => throw const SocketException('offline');
      await queue().pushReadyDrafts(operationId: 'op-1');
      server.onPost = (_) async => throw const CertificationV2UploadException(
        400,
        '{"message":"Add photo"}',
      );
      final result = await queue().pushReadyDrafts(operationId: 'op-1');
      expect(server.posts, hasLength(2));
      expect(server.posts.first, server.posts.last);
      expect(result.corrections, 1);
      expect((await record('one'))['status'], 'NEEDS_CORRECTION');
    },
  );

  test(
    'missing references are reported instead of silently skipping processing records',
    () async {
      await draft('one', status: 'PENDING');
      expect(await local.readyDraftCount(operationId: 'op-1'), 1);
      final result = await queue().pushReadyDrafts(operationId: 'op-1');
      expect(result.blocked, 1);
      expect((await record('one'))['error_detail'], contains('support'));
      expect(server.posts, isEmpty);
    },
  );

  test(
    'request is durable before POST; restart retries the exact original body',
    () async {
      await draft('one');
      server.onPost = (body) async {
        final saved = (await local.pendingUploads()).single;
        expect(jsonDecode(saved['response_json'] as String)['_request'], body);
        expect((await record('one'))['status'], 'AWAITING_CONFIRMATION');
        throw const SocketException('reply lost');
      };
      expect((await queue().pushReadyDrafts(operationId: 'op-1')).failed, 1);
      final original = jsonEncode(server.posts.single);
      expect(await local.readyDraftCount(operationId: 'op-1'), 1);
      await database.close();
      // Reopen the actual SQLite file, not a memory fake.
      local = CertificationV2LocalRepository(database: database);
      server.onPost = (body) async => _response(body, ['APPLIED']);
      await queue().pushReadyDrafts(operationId: 'op-1');
      expect(jsonEncode(server.posts.last), original);
      expect((await record('one'))['status'], 'APPLIED');
      expect(await local.readyDraftCount(operationId: 'op-1'), 0);
      expect(await local.pendingUploads(), isEmpty);
    },
  );

  test(
    'accepted upload with GET failure stays PENDING; next push only GETs',
    () async {
      await draft('one');
      server.onPost = (body) async =>
          _response(body, ['PENDING'], batch: 'RECEIVED');
      server.onGet = (_) async => throw const SocketException('offline');
      await queue().pushReadyDrafts(operationId: 'op-1');
      expect((await record('one'))['status'], 'PENDING');
      expect(
        (await record('one'))['error_detail'],
        contains('last confirmed status'),
      );
      server.onGet = (_) async => _response(server.posts.single, ['APPLIED']);
      await queue().pushReadyDrafts(operationId: 'op-1');
      expect(server.posts, hasLength(1));
      expect((await record('one'))['status'], 'APPLIED');
      expect((await record('one'))['error_detail'], isNull);
    },
  );

  test(
    'mixed item results use individual server statuses and messages',
    () async {
      for (final id in ['one', 'two', 'three']) {
        await draft(id);
      }
      server.onPost = (body) async => _response(body, [
        'APPLIED',
        'REJECTED',
        'NEEDS_REVIEW',
      ], batch: 'PARTIAL');
      await queue().pushReadyDrafts(operationId: 'op-1');
      expect((await record('one'))['status'], 'APPLIED');
      expect((await record('two'))['status'], 'REJECTED');
      expect((await record('three'))['status'], 'NEEDS_REVIEW');
      expect((await record('two'))['error_detail'], 'server explanation');
      server.onGet = (_) async => _response(server.posts.single, [
        'APPLIED',
        'REJECTED',
        'APPLIED',
      ], batch: 'PARTIAL');
      await queue().pollProcessingBatches();
      expect((await record('three'))['status'], 'APPLIED');
      expect(server.posts, hasLength(1));
    },
  );

  test('FAILED batch does not invent a FAILED item status', () async {
    await draft('one');
    server.onPost = (body) async =>
        _response(body, ['PENDING'], batch: 'FAILED');
    await queue().pushReadyDrafts(operationId: 'op-1');
    expect((await record('one'))['status'], 'PENDING');
    server.onGet = (_) async => _response(server.posts.single, ['APPLIED']);
    await queue().pollProcessingBatches();
    expect((await record('one'))['status'], 'APPLIED');
  });

  for (final code in [400, 401, 403, 409, 500]) {
    test(
      'HTTP $code produces correction, blocked or uncertain state',
      () async {
        await draft('one');
        server.onPost = (_) async => throw CertificationV2UploadException(
          code,
          '{"message":"specific server issue"}',
        );
        await queue().pushReadyDrafts(operationId: 'op-1');
        expect(
          (await record('one'))['status'],
          code == 400
              ? 'NEEDS_CORRECTION'
              : [401, 403, 409].contains(code)
              ? 'UPLOAD_BLOCKED'
              : 'AWAITING_CONFIRMATION',
        );
        expect(
          (await record('one'))['error_detail'],
          contains('specific server issue'),
        );
        if (code != 400) {
          server.onPost = (body) async => _response(body, ['APPLIED']);
          await queue().pushReadyDrafts(operationId: 'op-1');
          expect(server.posts.last, server.posts.first);
        } else {
          expect(await local.pendingUploads(), isEmpty);
        }
      },
    );
  }

  test(
    'content conflicts require correction and retain the server explanation',
    () async {
      await draft('one');
      server.onPost = (_) async => throw const CertificationV2UploadException(
        409,
        '{"message":"ITEM_ALREADY_APPLIED: changed content"}',
      );
      await queue().pushReadyDrafts(operationId: 'op-1');
      expect((await record('one'))['status'], 'NEEDS_CORRECTION');
      expect(
        (await record('one'))['error_detail'],
        contains('ITEM_ALREADY_APPLIED'),
      );
    },
  );

  test(
    'background never POSTs uncertain uploads; manual recovery respects operation',
    () async {
      await draft('one');
      server.onPost = (_) async => throw const SocketException('offline');
      await queue().pushReadyDrafts(operationId: 'op-1');
      await queue().pollProcessingBatches();
      await queue().pushReadyDrafts(operationId: 'op-2');
      expect(server.posts, hasLength(1));
      expect(server.gets, isEmpty);
    },
  );

  test('overlapping pushes across instances submit one batch', () async {
    await draft('one');
    final entered = Completer<void>();
    final release = Completer<void>();
    server.onPost = (body) async {
      entered.complete();
      await release.future;
      return _response(body, ['APPLIED']);
    };
    final first = queue().pushReadyDrafts(operationId: 'op-1');
    await entered.future;
    final second = queue().pushReadyDrafts(operationId: 'op-1');
    release.complete();
    await Future.wait([first, second]);
    expect(server.posts, hasLength(1));
  });

  test(
    'warehouse recovery uses the warehouse endpoint and retained body',
    () async {
      await draft('one', type: 'WAREHOUSE_OWNER');
      server.onPost = (_) async => throw const SocketException('offline');
      await queue().pushReadyDrafts(operationId: 'op-1');
      server.onPost = (body) async => _response(body, ['APPLIED']);
      await queue().pushReadyDrafts(operationId: 'op-1');
      expect(server.types, ['WAREHOUSE_OWNER', 'WAREHOUSE_OWNER']);
      expect(server.posts.first, server.posts.last);
    },
  );

  test(
    'status progressing before later GET failure keeps latest status/message',
    () async {
      await draft('one');
      server.onPost = (body) async =>
          _response(body, ['PENDING'], batch: 'RECEIVED');
      server.onGet = (_) async {
        if (server.gets.length == 1) {
          return _response(server.posts.single, [
            'CLASSIFIED',
          ], batch: 'PROCESSING');
        }
        throw const SocketException('offline');
      };
      await queue(polls: 2).pushReadyDrafts(operationId: 'op-1');
      expect((await record('one'))['status'], 'CLASSIFIED');
      expect(
        (await record('one'))['error_detail'],
        contains('last confirmed status'),
      );
    },
  );

  test(
    'missing server ID keeps the original request for safe recovery',
    () async {
      await draft('one');
      server.onPost = (_) async => {'status': 'RECEIVED'};
      await queue().pushReadyDrafts(operationId: 'op-1');
      expect((await record('one'))['status'], 'AWAITING_CONFIRMATION');
      expect((await local.pendingUploads()).single['batch_id'], isNull);
    },
  );

  test('review records count as synced when clearing synced records', () async {
    await draft('one', status: 'APPLIED');
    await draft('two', status: 'NEEDS_REVIEW');
    expect(await local.activeSyncCount(), 0);
    expect(await local.purgeSyncedDrafts(), 2);
    expect(await local.loadDrafts(), isEmpty);
  });

  test(
    'old batch refresh cannot overwrite a corrected or newer draft',
    () async {
      await draft('one');
      server.onPost = (body) async =>
          _response(body, ['REJECTED'], batch: 'PARTIAL');
      await queue().pushReadyDrafts(operationId: 'op-1');
      final oldBody = server.posts.single;
      await draft('one'); // Editing deliberately clears the old upload binding.
      server.onGet = (_) async =>
          _response(oldBody, ['REJECTED'], batch: 'PARTIAL');
      await queue().pollProcessingBatches();
      expect((await record('one'))['status'], 'READY_TO_SYNC');
      server.onPost = (body) async => _response(body, ['APPLIED']);
      await queue().pushReadyDrafts(operationId: 'op-1');
      await queue().pollProcessingBatches();
      expect((await record('one'))['status'], 'APPLIED');
    },
  );

  test('card Upload submits only the selected ready application', () async {
    await draft('one');
    await draft('two');
    await draft('other-operation', operation: 'op-2');
    server.onPost = (body) async => _response(body, ['APPLIED']);
    await queue().runDraftAction(operationId: 'op-1', clientItemId: 'one');
    expect(
      (server.posts.single['items'] as List).single['clientItemId'],
      'one',
    );
    expect((await record('one'))['status'], 'APPLIED');
    expect((await record('two'))['status'], 'READY_TO_SYNC');
    expect((await record('other-operation'))['status'], 'READY_TO_SYNC');
  });

  test(
    'card Retry confirmation reuses the entire batch and leaves new drafts alone',
    () async {
      await draft('one');
      await draft('two');
      server.onPost = (_) async => throw const SocketException('reply lost');
      await queue().pushReadyDrafts(operationId: 'op-1');
      final original = server.posts.single;
      await draft('unrelated');
      server.onPost = (body) async => _response(body, ['APPLIED', 'APPLIED']);
      await queue().runDraftAction(operationId: 'op-1', clientItemId: 'two');
      expect(server.posts.last, original);
      expect((await record('one'))['status'], 'APPLIED');
      expect((await record('two'))['status'], 'APPLIED');
      expect((await record('unrelated'))['status'], 'READY_TO_SYNC');
    },
  );

  test('card Check status only GETs its accepted batch', () async {
    await draft('one');
    server.onPost = (body) async =>
        _response(body, ['PENDING'], batch: 'RECEIVED');
    await queue(polls: 0).pushReadyDrafts(operationId: 'op-1');
    await draft('unrelated');
    server.onGet = (_) async => _response(server.posts.single, ['APPLIED']);
    await queue().runDraftAction(operationId: 'op-1', clientItemId: 'one');
    expect(server.posts, hasLength(1));
    expect(server.gets, ['server-batch']);
    expect((await record('one'))['status'], 'APPLIED');
    expect((await record('unrelated'))['status'], 'READY_TO_SYNC');
  });

  for (final status in [
    'APPLIED',
    'NEEDS_REVIEW',
    'DRAFT',
    'REJECTED',
    'NEEDS_CORRECTION',
  ]) {
    test('stale card action never uploads a $status application', () async {
      await draft('one', status: status);
      await queue().runDraftAction(operationId: 'op-1', clientItemId: 'one');
      expect(server.posts, isEmpty);
      expect(server.gets, isEmpty);
      expect((await record('one'))['status'], status);
    });
  }

  test(
    'card Check status with missing batch reference does not reupload',
    () async {
      await draft('one', status: 'PENDING');
      final result = await queue().runDraftAction(
        operationId: 'op-1',
        clientItemId: 'one',
      );
      expect(result.blocked, 1);
      expect(result.message, contains('support'));
      expect(server.posts, isEmpty);
    },
  );

  test(
    'card Check status failure keeps last server status and explains issue',
    () async {
      await draft('one');
      server.onPost = (body) async =>
          _response(body, ['PENDING'], batch: 'RECEIVED');
      await queue(polls: 0).pushReadyDrafts(operationId: 'op-1');
      final result = await queue().runDraftAction(
        operationId: 'op-1',
        clientItemId: 'one',
      );
      expect(result.failed, 1);
      expect((await record('one'))['status'], 'PENDING');
      expect(
        (await record('one'))['error_detail'],
        contains('Could not refresh'),
      );
      expect(server.posts, hasLength(1));
    },
  );

  test(
    'card retry for legacy RETRY and blocked uploads preserves scope',
    () async {
      await draft('one', status: 'RETRY');
      await draft('unrelated');
      server.onPost = (_) async => throw const CertificationV2UploadException(
        409,
        '{"message":"operation closed"}',
      );
      await queue().runDraftAction(operationId: 'op-1', clientItemId: 'one');
      expect((await record('one'))['status'], 'UPLOAD_BLOCKED');
      final original = server.posts.single;
      server.onPost = (body) async => _response(body, ['APPLIED']);
      await queue().runDraftAction(operationId: 'op-1', clientItemId: 'one');
      expect(server.posts.last, original);
      expect((await record('unrelated'))['status'], 'READY_TO_SYNC');
    },
  );

  test(
    'missing item results keep checking the accepted batch without reupload',
    () async {
      await draft('one');
      server.onPost = (body) async => _response(body, []);
      await queue().pushReadyDrafts(operationId: 'op-1');
      expect((await record('one'))['status'], 'AWAITING_CONFIRMATION');
      expect((await local.pendingUploads()).single['status'], 'FOLLOW_UP');
      server.onGet = (_) async => _response(server.posts.single, ['APPLIED']);
      await queue().pushReadyDrafts(operationId: 'op-1');
      expect(server.posts, hasLength(1));
      expect((await record('one'))['status'], 'APPLIED');
    },
  );

  test(
    'v14 upgrade adds attempt binding without losing existing drafts',
    () async {
      final db = await database.database;
      await draft('one', status: 'RETRY');
      await db.execute(
        'ALTER TABLE ${DbConstants.certificationV2Drafts} DROP COLUMN client_batch_id',
      );
      await DatabaseMigrations.onUpgrade(db, 14, 15);
      expect((await record('one'))['status'], 'RETRY');
      final columns = await db.rawQuery(
        'PRAGMA table_info(${DbConstants.certificationV2Drafts})',
      );
      expect(
        columns.any((column) => column['name'] == 'client_batch_id'),
        isTrue,
      );
    },
  );

  test(
    'automatic push uploads ready records only for the selected operation',
    () async {
      await draft('ready');
      await draft('retry', status: 'RETRY');
      await draft('unfinished', status: 'DRAFT');
      await draft('correction', status: 'NEEDS_CORRECTION');
      await draft('other', operation: 'op-2');
      server.onPost = (body) async => _response(body, ['APPLIED', 'APPLIED']);
      await queue().pushReadyDrafts(operationId: 'op-1', automatic: true);
      expect(server.posts.single['items'], hasLength(2));
      expect((await record('ready'))['status'], 'APPLIED');
      expect((await record('retry'))['status'], 'APPLIED');
      expect((await record('unfinished'))['status'], 'DRAFT');
      expect((await record('correction'))['status'], 'NEEDS_CORRECTION');
      expect((await record('other'))['status'], 'READY_TO_SYNC');
    },
  );

  test(
    'automatic recovery preserves uncertain request; blocked retry stays manual',
    () async {
      await draft('one');
      server.onPost = (_) async => throw const SocketException('reply lost');
      await queue().pushReadyDrafts(operationId: 'op-1', automatic: true);
      final original = jsonEncode(server.posts.single);
      server.onPost = (_) async =>
          throw const CertificationV2UploadException(403, '{}');
      await queue().pushReadyDrafts(operationId: 'op-1', automatic: true);
      expect(jsonEncode(server.posts.last), original);
      expect((await record('one'))['status'], 'UPLOAD_BLOCKED');
      await queue().pushReadyDrafts(operationId: 'op-1', automatic: true);
      expect(server.posts, hasLength(2));
      server.onPost = (body) async => _response(body, ['APPLIED']);
      await queue().pushReadyDrafts(operationId: 'op-1');
      expect(server.posts, hasLength(3));
      expect(jsonEncode(server.posts.last), original);
    },
  );

  test('a changed account context prevents POST and response writes', () async {
    await draft('one');
    var valid = true;
    server.onPost = (body) async {
      valid = false;
      return _response(body, ['APPLIED']);
    };
    final guarded = CertificationV2UploadQueue(
      local: local,
      upload: server,
      validateContext: () async {
        if (!valid) throw StateError('account changed');
      },
    );
    await expectLater(
      guarded.pushReadyDrafts(operationId: 'op-1', automatic: true),
      throwsStateError,
    );
    expect((await record('one'))['status'], 'AWAITING_CONFIRMATION');
    await expectLater(
      guarded.pushReadyDrafts(operationId: 'op-1', automatic: true),
      throwsStateError,
    );
    expect(server.posts, hasLength(1));
  });

  test(
    'independent database connections cannot own the upload lease together',
    () async {
      final second = DatabaseService.forTesting(
        databaseDirectory: directory.path,
      );
      await second.activateWorkspace(List.filled(64, 'a').join());
      try {
        final firstDb = await database.database;
        final secondDb = await second.database;
        final entered = Completer<void>();
        final release = Completer<void>();
        final first = UploadLease(firstDb).run((check) async {
          entered.complete();
          await release.future;
          await check();
        });
        await entered.future;
        await expectLater(
          UploadLease(secondDb).run((_) async {}),
          throwsA(isA<UploadBusyException>()),
        );
        release.complete();
        await first;
        await UploadLease(secondDb).run((check) => check());
        // Closing the worker connection must not close the foreground handle.
        await second.close();
        expect(await firstDb.rawQuery('SELECT 1'), isNotEmpty);
      } finally {
        await second.deactivateWorkspace();
      }
    },
  );

  test('expired lease is recoverable and fences the previous owner', () async {
    final db = await database.database;
    await UploadLease(db).run((oldCheck) async {
      await db.update(DbConstants.uploadLease, {'expires_at': 0});
      await UploadLease(db).run((newCheck) async {
        await expectLater(oldCheck(), throwsA(isA<UploadBusyException>()));
        await newCheck();
      });
    });
  });

  test(
    'automatic status refresh adopts backend result without resubmitting',
    () async {
      await draft('one');
      server.onPost = (body) async =>
          _response(body, ['PENDING'], batch: 'RECEIVED');
      await queue(
        polls: 0,
      ).pushReadyDrafts(operationId: 'op-1', automatic: true);
      expect((await record('one'))['status'], 'PENDING');
      await database.close();
      server.onGet = (_) async => _response(server.posts.single, ['APPLIED']);
      await queue(
        polls: 0,
      ).pushReadyDrafts(operationId: 'op-1', automatic: true);
      expect(server.posts, hasLength(1));
      expect((await record('one'))['status'], 'APPLIED');
    },
  );

  test('v15 upgrade adds upload coordination without losing drafts', () async {
    final db = await database.database;
    await draft('one');
    await db.execute('DROP TABLE ${DbConstants.uploadLease}');
    await DatabaseMigrations.onUpgrade(db, 15, 16);
    await UploadLease(db).run((check) => check());
    expect((await record('one'))['status'], 'READY_TO_SYNC');
  });

  testWidgets(
    'badges reflect server statuses and distinguish local upload issues',
    (tester) async {
      for (final entry in {
        'APPLIED': 'Synced',
        'PENDING': 'Processing',
        'CLASSIFIED': 'Processing',
        'REJECTED': 'Rejected',
        'NEEDS_REVIEW': 'Synced',
        'FAILED': 'Processing issue',
        'RETRY': 'Upload interrupted',
        'AWAITING_CONFIRMATION': 'Awaiting confirmation',
        'UPLOAD_BLOCKED': 'Upload blocked',
        'FUTURE_STATUS': 'FUTURE STATUS',
      }.entries) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CertificationDraftStatusBadge(status: entry.key),
            ),
          ),
        );
        expect(find.text(entry.value), findsOneWidget);
      }
    },
  );
}

Map<String, dynamic> _response(
  Map<String, dynamic> request,
  List<String> statuses, {
  String batch = 'PROCESSED',
}) => {
  'id': 'server-batch',
  'clientBatchId': request['clientBatchId'],
  'status': batch,
  'items': [
    for (var i = 0; i < statuses.length; i++)
      {
        'clientItemId': (request['items'] as List)[i]['clientItemId'],
        'status': statuses[i],
        'errorDetail': statuses[i] == 'APPLIED' ? null : 'server explanation',
      },
  ],
};

class _Server extends CertificationV2UploadRepository {
  final posts = <Map<String, dynamic>>[];
  final types = <String>[];
  final gets = <String>[];
  late Future<Map<String, dynamic>> Function(Map<String, dynamic>) onPost;
  Future<Map<String, dynamic>> Function(String) onGet = (_) async =>
      throw const SocketException('GET unavailable');

  Future<Map<String, dynamic>> _submit(String type, Map<String, dynamic> body) {
    types.add(type);
    posts.add(jsonDecode(jsonEncode(body)) as Map<String, dynamic>);
    return onPost(body);
  }

  @override
  Future<Map<String, dynamic>> submitProducer(Map<String, dynamic> batch) =>
      _submit('PRODUCER', batch);
  @override
  Future<Map<String, dynamic>> submitWarehouse(Map<String, dynamic> batch) =>
      _submit('WAREHOUSE_OWNER', batch);
  @override
  Future<Map<String, dynamic>> status(String batchId) {
    gets.add(batchId);
    return onGet(batchId);
  }
}
