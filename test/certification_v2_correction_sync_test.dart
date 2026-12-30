import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:copramis_tool/app/core/config/environment_config.dart';

import 'package:copramis_tool/app/core/services/database/database_constants.dart';
import 'package:copramis_tool/app/core/services/database/database_migrations.dart';
import 'package:copramis_tool/app/core/services/database/database_service.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_correction_sync_state.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_correction_sync.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_sync_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_upload_queue.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_upload_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const operation = OfflineOperation(
  id: 'op',
  code: 'OP',
  name: 'Operation',
  registrationType: OfflineRegistrationType.producer,
  operationType: OfflineOperationType.agent,
  wardIds: [],
  wardNames: [],
  status: 'ACTIVE',
  pendingCorrectionCount: 1,
);

Map<String, dynamic> correction({
  String item = 'attempt-a',
  String client = 'registration',
}) => {
  'id': item,
  'batchId': 'batch-$item',
  'participantId': 'participant',
  'operationId': 'op',
  'clientItemId': client,
  'status': 'REJECTED',
  'correctionStatus': 'AWAITING_DELIVERY',
  'supersededByItemId': null,
  'errorDetail': 'Correct the boundary',
  'payload': {
    'party': {'legalName': 'Original'},
    'producer': {'farms': []},
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late DatabaseService database;
  late CertificationV2LocalRepository local;
  late _Api api;
  late _Sync sync;
  CertificationV2CorrectionSync coordinator() =>
      CertificationV2CorrectionSync(local: local, sync: sync, api: api);
  Future<Map<String, dynamic>> draft() async =>
      (await local.loadDrafts()).single;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    dotenv.testLoad(
      fileInput: 'ENVIRONMENT=development\nDEV_CORRECTIONS_ENABLED=true',
    );
    resetCorrectionSyncStatus();
    directory = await Directory.systemTemp.createTemp('correction_sync_');
    database = DatabaseService.forTesting(databaseDirectory: directory.path);
    await database.activateWorkspace('a' * 64);
    local = CertificationV2LocalRepository(database: database);
    api = _Api();
    sync = _Sync();
  });
  tearDown(() async {
    resetCorrectionSyncStatus();
    await database.deactivateWorkspace();
    await directory.delete(recursive: true);
  });

  test('disabled correction feature skips requests and loader', () async {
    dotenv.testLoad(
      fileInput: 'ENVIRONMENT=development\nDEV_CORRECTIONS_ENABLED=false',
    );
    sync.fail = true;
    await coordinator().refresh();
    expect(EnvironmentConfig.correctionsEnabled, isFalse);
    expect(api.acks, isEmpty);
    expect(await local.loadDrafts(), isEmpty);
    expect(correctionSyncStatus.value.phase, CorrectionSyncPhase.idle);
  });

  test('correction flag follows the selected environment', () {
    dotenv.testLoad(
      fileInput:
          'ENVIRONMENT=production\nDEV_CORRECTIONS_ENABLED=true\nPROD_CORRECTIONS_ENABLED=false',
    );
    expect(EnvironmentConfig.correctionsEnabled, isFalse);
    dotenv.testLoad(
      fileInput: 'ENVIRONMENT=production\nPROD_CORRECTIONS_ENABLED=true',
    );
    expect(EnvironmentConfig.correctionsEnabled, isTrue);
  });

  test(
    'status stays loading across operations and correction download then clears',
    () async {
      final entered = Completer<void>();
      final gate = Completer<void>();
      api.page = (_, _) async {
        entered.complete();
        await gate.future;
        return {
          'content': [correction()],
          'last': true,
        };
      };
      final request = coordinator().refresh();
      expect(correctionSyncStatus.value.phase, CorrectionSyncPhase.loading);
      await entered.future;
      expect(correctionSyncStatus.value.phase, CorrectionSyncPhase.loading);
      gate.complete();
      await request;
      expect(correctionSyncStatus.value.phase, CorrectionSyncPhase.idle);
    },
  );

  test(
    'operations timeout publishes retryable error and a retry clears it',
    () async {
      sync.error = const CertificationV2SyncException(408, 'timeout');
      await expectLater(
        coordinator().refresh(),
        throwsA(isA<CertificationV2SyncException>()),
      );
      expect(correctionSyncStatus.value.phase, CorrectionSyncPhase.failed);
      expect(correctionSyncStatus.value.message, contains('too long'));
      sync.error = null;
      await coordinator().refresh();
      expect(correctionSyncStatus.value.phase, CorrectionSyncPhase.idle);
    },
  );

  test(
    'partial download and acknowledgement failures do not report success',
    () async {
      api.failAck = true;
      await coordinator().refresh();
      expect(correctionSyncStatus.value.phase, CorrectionSyncPhase.failed);
      api.failAck = false;
      await coordinator().refresh();
      expect(correctionSyncStatus.value.phase, CorrectionSyncPhase.idle);
      api.page = (_, _) async => throw const SocketException('download failed');
      await coordinator().refresh();
      expect(correctionSyncStatus.value.phase, CorrectionSyncPhase.failed);
    },
  );

  test(
    'reset during request prevents a late error reviving logged-out UI',
    () async {
      final entered = Completer<void>();
      final gate = Completer<void>();
      api.page = (_, _) async {
        entered.complete();
        await gate.future;
        throw const SocketException('late error');
      };
      final request = coordinator().refresh();
      await entered.future;
      resetCorrectionSyncStatus();
      gate.complete();
      await request;
      expect(correctionSyncStatus.value.phase, CorrectionSyncPhase.idle);
    },
  );

  test(
    'restores after handover cleanup, acknowledges server ID, never pushes unedited data',
    () async {
      await local.saveDraft(
        operationId: 'op',
        registrationType: 'PRODUCER',
        clientItemId: 'registration',
        payload: {},
        status: 'NEEDS_REVIEW',
      );
      await local.purgeSyncedDrafts();
      await coordinator().refresh();
      expect((await draft())['client_item_id'], 'registration');
      expect((await draft())['status'], 'NEEDS_CORRECTION');
      expect((await draft())['error_detail'], 'Correct the boundary');
      expect(api.acks, ['attempt-a']);
      expect(await local.pendingCorrectionAcknowledgements(), isEmpty);
      await CertificationV2UploadQueue(
        local: local,
        upload: api,
      ).pushReadyDrafts(operationId: 'op');
      expect(api.posts, isEmpty);
    },
  );

  test(
    'repeated delivered downloads preserve offline edits across database reopen',
    () async {
      await coordinator().refresh();
      await local.saveDraft(
        operationId: 'op',
        registrationType: 'PRODUCER',
        clientItemId: 'registration',
        payload: {
          'party': {'legalName': 'Edited'},
        },
        status: 'READY_TO_SYNC',
      );
      await database.close();
      await coordinator().refresh();
      expect((await draft())['payload']['party']['legalName'], 'Edited');
      expect((await draft())['status'], 'READY_TO_SYNC');
      expect(api.acks, ['attempt-a']);
    },
  );

  test(
    'corrected upload keeps client item ID, creates fresh batch, and tracks later rejection',
    () async {
      await coordinator().refresh();
      await local.saveDraft(
        operationId: 'op',
        registrationType: 'PRODUCER',
        clientItemId: 'registration',
        payload: {
          'party': {'legalName': 'Edited'},
        },
        status: 'READY_TO_SYNC',
      );
      await CertificationV2UploadQueue(
        local: local,
        upload: api,
        pollAttempts: 0,
      ).pushReadyDrafts(operationId: 'op');
      final request = api.posts.single;
      expect(request['items'][0]['clientItemId'], 'registration');
      expect(request['clientBatchId'], isNot('batch-attempt-a'));
      api.page = (_, _) async => {
        'content': [correction(item: 'attempt-b')],
        'last': true,
      };
      await coordinator().refresh();
      expect(api.acks, ['attempt-a', 'attempt-b']);
      expect((await draft())['status'], 'NEEDS_CORRECTION');
      expect(await local.loadDrafts(), hasLength(1));
    },
  );

  test(
    'reads all pages before acknowledgements reorder the server list',
    () async {
      api.page = (_, page) async {
        api.events.add('page-$page');
        return {
          'content': [correction(item: 'item-$page', client: 'client-$page')],
          'page': {'totalPages': 2},
        };
      };
      await coordinator().refresh();
      expect(api.events.take(2), ['page-0', 'page-1']);
      expect(api.acks.toSet(), {'item-0', 'item-1'});
      expect(api.ackBatches.single.toSet(), {'item-0', 'item-1'});
      expect(await local.loadDrafts(), hasLength(2));
    },
  );

  test('failed later page does not acknowledge a partial download', () async {
    api.page = (_, page) async {
      if (page == 1) throw const SocketException('offline');
      return {
        'content': [correction(item: 'item-0', client: 'client-0')],
        'page': {'totalPages': 2},
      };
    };
    await coordinator().refresh();
    expect(api.acks, isEmpty);
    expect(await local.loadDrafts(), isEmpty);
    expect(await local.pendingCorrectionAcknowledgements(), isEmpty);
  });

  test(
    'failed acknowledgement is durable and retries even when operation refresh fails',
    () async {
      api.failAck = true;
      await coordinator().refresh();
      expect(await local.pendingCorrectionAcknowledgements(), hasLength(1));
      await database.close();
      api.failAck = false;
      sync.fail = true;
      await expectLater(
        coordinator().refresh(),
        throwsA(isA<SocketException>()),
      );
      expect(await local.pendingCorrectionAcknowledgements(), isEmpty);
    },
  );

  test('storage failure never acknowledges a correction', () async {
    await local.saveDraft(
      operationId: 'other-operation',
      registrationType: 'PRODUCER',
      clientItemId: 'registration',
      payload: {},
      status: 'DRAFT',
    );
    await coordinator().refresh();
    expect(api.acks, isEmpty);
    expect((await draft())['operation_id'], 'other-operation');
  });

  test(
    'account switch during response cannot import into the next workspace',
    () async {
      api.page = (_, _) async {
        await database.activateWorkspace('b' * 64);
        return {
          'content': [correction()],
          'last': true,
        };
      };
      await expectLater(coordinator().refresh(), throwsStateError);
      expect(await local.loadDrafts(), isEmpty);
      expect(api.acks, isEmpty);
    },
  );

  test('overlapping refreshes are coalesced', () async {
    final gate = Completer<void>();
    var requests = 0;
    api.page = (_, _) async {
      requests++;
      await gate.future;
      return {
        'content': [correction()],
        'last': true,
      };
    };
    final first = coordinator().refresh();
    final second = coordinator().refresh();
    gate.complete();
    await Future.wait([first, second]);
    expect(requests, 1);
    expect(api.acks, hasLength(1));
  });

  test(
    'null historic payload retains instructions and stable ID for manual recreation',
    () async {
      api.page = (_, _) async => {
        'content': [
          {...correction(), 'payload': null, 'payloadPurgedAt': '2026-12-01'},
        ],
        'last': true,
      };
      await coordinator().refresh();
      expect((await draft())['client_item_id'], 'registration');
      expect((await draft())['payload'], isEmpty);
      expect((await draft())['error_detail'], contains('Re-enter'));
    },
  );

  test(
    'v16 upgrade retains drafts and adds durable correction storage',
    () async {
      await local.saveDraft(
        operationId: 'op',
        registrationType: 'PRODUCER',
        payload: {'saved': true},
      );
      final db = await database.database;
      await db.execute('DROP TABLE ${DbConstants.certificationV2Corrections}');
      await DatabaseMigrations.onUpgrade(db, 16, 17);
      expect((await draft())['payload']['saved'], isTrue);
      await coordinator().refresh();
      expect(api.acks, ['attempt-a']);
    },
  );

  test(
    'correction recovers lost receipt without replaying original upload',
    () async {
      await local.saveDraft(
        operationId: 'op',
        registrationType: 'PRODUCER',
        clientItemId: 'registration',
        payload: {},
      );
      await local.prepareUpload(
        body: {
          'operationId': 'op',
          'clientBatchId': 'original-upload',
          'items': [
            {'clientItemId': 'registration'},
          ],
        },
        registrationType: 'PRODUCER',
      );
      await coordinator().refresh();
      final pending = (await local.pendingUploads()).single;
      expect(pending['batch_id'], 'batch-attempt-a');
      expect((await draft())['status'], 'NEEDS_CORRECTION');
      await CertificationV2UploadQueue(
        local: local,
        upload: api,
      ).pushReadyDrafts(operationId: 'op');
      expect(api.posts, isEmpty);
    },
  );
}

class _Sync extends CertificationV2SyncRepository {
  bool fail = false;
  Object? error;
  @override
  Future<List<OfflineOperation>> loadOperations() async {
    if (error != null) throw error!;
    if (fail) throw const SocketException('offline');
    return [operation];
  }
}

class _Api extends CertificationV2UploadRepository {
  final acks = <String>[];
  final ackBatches = <List<String>>[];
  final posts = <Map<String, dynamic>>[];
  final events = <String>[];
  bool failAck = false;
  Future<Map<String, dynamic>> Function(String, int) page = (_, _) async => {
    'content': [correction()],
    'last': true,
  };
  @override
  Future<Map<String, dynamic>> corrections(
    String operationId, {
    int page = 0,
    int size = 25,
  }) => this.page(operationId, page);
  @override
  Future<List<Map<String, dynamic>>> acknowledgeCorrections(
    List<String> itemIds,
  ) async {
    ackBatches.add(List.of(itemIds));
    if (failAck) throw const SocketException('ACK reply lost');
    return Future.wait(itemIds.map(acknowledgeCorrection));
  }

  @override
  Future<Map<String, dynamic>> acknowledgeCorrection(String itemId) async {
    if (failAck) throw const SocketException('ACK reply lost');
    acks.add(itemId);
    events.add('ack-$itemId');
    return {
      'itemId': itemId,
      'operationId': 'op',
      'clientItemId': itemId.startsWith('item-')
          ? 'client-${itemId.substring(5)}'
          : 'registration',
      'correctionStatus': 'DELIVERED',
      'correctionDeliveredAt': '2026-12-15T00:00:00Z',
    };
  }

  @override
  Future<Map<String, dynamic>> submitProducer(
    Map<String, dynamic> batch,
  ) async {
    posts.add(jsonDecode(jsonEncode(batch)) as Map<String, dynamic>);
    return {
      'id': 'new-server-batch',
      'clientBatchId': batch['clientBatchId'],
      'operationId': batch['operationId'],
      'status': 'PROCESSED',
      'items': [
        {
          'itemId': 'replacement',
          'clientItemId': batch['items'][0]['clientItemId'],
          'status': 'APPLIED',
        },
      ],
    };
  }
}
