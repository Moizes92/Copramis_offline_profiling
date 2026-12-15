import 'dart:convert';
import 'dart:io';

import 'package:copramis_tool/app/core/services/database/database_service.dart';
import 'package:copramis_tool/app/core/services/database/local_account_workspace_service.dart';
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_sync_repository.dart';
import 'package:copramis_tool/app/features/dashboard/controllers/certification_dashboard_controller.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_list.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _statuses = [
  'DRAFT',
  'READY_TO_SYNC',
  'AWAITING_CONFIRMATION',
  'APPLIED',
  'NEEDS_REVIEW',
  'NEEDS_CORRECTION',
];

String _token(String user) {
  final claims = base64Url
      .encode(utf8.encode(jsonEncode({'sub': user})))
      .replaceAll('=', '');
  return 'e30.$claims.signature';
}

OfflineOperation _operation(String id) => OfflineOperation(
  id: id,
  code: id,
  name: id,
  registrationType: OfflineRegistrationType.producer,
  operationType: OfflineOperationType.agent,
  wardIds: const [],
  wardNames: const [],
  status: 'ACTIVE',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late DatabaseService database;
  late CertificationV2LocalRepository local;
  late SecureStorageService storage;
  late LocalAccountWorkspaceService workspace;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    dotenv.testLoad(fileInput: 'ENVIRONMENT=development');
    FlutterSecureStorage.setMockInitialValues({
      'access_token': _token('agent-a'),
      'active_auth_realm': 'portal',
    });
    storage = SecureStorageService();
    directory = await Directory.systemTemp.createTemp('operation_restoration_');
    database = DatabaseService.forTesting(databaseDirectory: directory.path);
    local = CertificationV2LocalRepository(database: database);
    workspace = LocalAccountWorkspaceService(
      database: database,
      storage: storage,
    );
    await workspace.activateForAuthenticatedUser(
      userId: 'agent-a',
      realm: 'portal',
    );
    await local.saveOperations([_operation('op-a'), _operation('op-b')]);
    for (final op in ['op-a', 'op-b']) {
      for (final kind in [
        'field-specs',
        'crops',
        'locations',
        'amcos',
        'documents',
      ]) {
        await local.saveReferenceData(operationId: op, kind: kind, payload: []);
      }
      for (final status in _statuses) {
        await local.saveDraft(
          operationId: op,
          registrationType: 'PRODUCER',
          clientItemId: '$op-$status',
          status: status,
          payload: {
            'name': '$op-$status',
            'documentBase64': List.filled(70000, 'a').join(),
          },
        );
      }
    }
    await storage.saveSelectedCertificationOperationId('op-a');
  });
  tearDown(() async {
    await database.deactivateWorkspace();
    await directory.delete(recursive: true);
    dotenv.clean();
  });

  CertificationDashboardController controller({
    SecureStorageService? selectedStorage,
    CertificationV2LocalRepository? selectedLocal,
  }) {
    final result = CertificationDashboardController(
      storage: selectedStorage ?? storage,
      local: selectedLocal ?? local,
      sync: CertificationV2SyncRepository(localRepository: local),
    );
    addTearDown(result.dispose);
    return result;
  }

  test(
    'restart without API credentials retains each operation and every status',
    () async {
      final before = await local.loadDrafts();
      for (final op in ['op-a', 'op-b']) {
        await storage.saveSelectedCertificationOperationId(op);
        await storage.clearApiSession();
        await database.deactivateWorkspace();
        expect(await workspace.restoreSavedWorkspace(), isTrue);
        final dashboard = controller();
        await dashboard.restoreOperation();
        expect(dashboard.state.operation?.id, op);
        expect(dashboard.state.loadError, isNull);
        expect(
          dashboard.state.drafts.map((row) => row['status']),
          unorderedEquals(_statuses),
        );
        expect(
          dashboard.state.drafts.every((row) => row['operation_id'] == op),
          isTrue,
        );
      }
      expect(await local.loadDrafts(), before);
    },
  );

  test(
    'logout clears access and restores the same account operation',
    () async {
      await storage.saveRefreshToken('refresh-token');
      await storage.saveIdToken(_token('agent-a'));
      await storage.saveTokenExpiry(DateTime.now());
      await storage.updateLastActiveTime();
      await storage.markDeviceLoggedIn();
      const secure = FlutterSecureStorage();
      await secure.write(key: 'saved_username', value: 'agent-a');
      await secure.write(key: 'saved_password', value: 'password');
      await workspace.deactivate();
      await storage.clearForLogout();
      expect(await secure.readAll(), {
        'selected_certification_operation_id_agent-a': 'op-a',
      });
      expect(await storage.hasTokens(), isFalse);
      expect(await storage.isDeviceLoggedIn(), isFalse);
      expect(await workspace.restoreSavedWorkspace(), isFalse);

      await storage.saveAccessToken(_token('agent-a'));
      await storage.saveActiveAuthRealm('portal');
      await workspace.activateForAuthenticatedUser(
        userId: 'agent-a',
        realm: 'portal',
      );
      final dashboard = controller();
      await dashboard.restoreOperation();
      expect(dashboard.state.operation?.id, 'op-a');
      expect(dashboard.state.isReady, isTrue);
      expect(dashboard.state.drafts, hasLength(6));
    },
  );

  test(
    'logout preserves isolated operation preferences for each account',
    () async {
      await workspace.deactivate();
      await storage.clearForLogout();
      await workspace.activateForAuthenticatedUser(
        userId: 'agent-b',
        realm: 'portal',
      );
      expect(await storage.getSelectedCertificationOperationId(), isNull);
      expect(await local.loadDrafts(), isEmpty);
      await storage.saveSelectedCertificationOperationId('agent-b-operation');
      await workspace.deactivate();
      await storage.clearForLogout();
      await workspace.activateForAuthenticatedUser(
        userId: 'agent-a',
        realm: 'portal',
      );
      expect(await storage.getSelectedCertificationOperationId(), 'op-a');
      expect(await local.loadDrafts(), hasLength(12));
      await workspace.deactivate();
      await storage.clearForLogout();
      await workspace.activateForAuthenticatedUser(
        userId: 'agent-b',
        realm: 'portal',
      );
      expect(
        await storage.getSelectedCertificationOperationId(),
        'agent-b-operation',
      );
      expect(await local.loadDrafts(), isEmpty);
    },
  );

  test('restored selection requires complete cached reference data', () async {
    final db = await database.database;
    await db.delete(
      'certification_v2_reference_data',
      where: 'operation_id = ? AND kind = ?',
      whereArgs: ['op-a', 'documents'],
    );
    await workspace.deactivate();
    await storage.clearForLogout();
    await workspace.activateForAuthenticatedUser(
      userId: 'agent-a',
      realm: 'portal',
    );
    final dashboard = controller();
    await dashboard.restoreOperation();
    expect(dashboard.state.operation?.id, 'op-a');
    expect(dashboard.state.isReady, isFalse);
  });

  for (final useClearAll in [false, true]) {
    test('full reset removes preferences (clearAll=$useClearAll)', () async {
      if (useClearAll) {
        await storage.clearAll();
      } else {
        await storage.clearDeviceAccess();
      }
      expect(await const FlutterSecureStorage().readAll(), isEmpty);
      await workspace.activateForAuthenticatedUser(
        userId: 'agent-a',
        realm: 'portal',
      );
      expect(await storage.getSelectedCertificationOperationId(), isNull);
    });
  }

  test(
    'existing per-user key works before and after durable identity is saved',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'access_token': _token('agent-a'),
        'selected_certification_operation_id_agent-a': 'op-b',
      });
      expect(await storage.getSelectedCertificationOperationId(), 'op-b');
      await storage.saveActiveLocalAccount(
        userId: 'agent-a',
        workspaceId: database.activeWorkspaceId!,
      );
      await storage.clearApiSession();
      expect(await storage.getSelectedCertificationOperationId(), 'op-b');
      await storage.saveSelectedCertificationOperationId('op-a');
      expect(await storage.getSelectedCertificationOperationId(), 'op-a');
      await storage.clearSelectedCertificationOperationId();
      expect(await storage.getSelectedCertificationOperationId(), isNull);
    },
  );

  test(
    'durable identity wins over another token and settings stay isolated',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'active_local_user_id': 'agent-a',
        'access_token': _token('agent-b'),
        'selected_certification_operation_id_agent-a': 'op-a',
        'selected_certification_operation_id_agent-b': 'op-b',
      });
      expect(await storage.getSelectedCertificationOperationId(), 'op-a');
      await storage.clearSelectedCertificationOperationId();
      await workspace.activateForAuthenticatedUser(
        userId: 'agent-b',
        realm: 'portal',
      );
      expect(await storage.getSelectedCertificationOperationId(), 'op-b');
      expect(await local.loadDrafts(), isEmpty);
      await workspace.activateForAuthenticatedUser(
        userId: 'agent-a',
        realm: 'portal',
      );
      expect(await storage.getSelectedCertificationOperationId(), isNull);
      expect(await local.loadDrafts(), hasLength(12));
    },
  );

  for (final missing in [null, 'removed-operation']) {
    test(
      'missing selection $missing does not guess another operation',
      () async {
        if (missing == null) {
          await storage.clearSelectedCertificationOperationId();
        } else {
          await storage.saveSelectedCertificationOperationId(missing);
        }
        final dashboard = controller();
        await dashboard.restoreOperation();
        expect(dashboard.state.operation, isNull);
        expect(dashboard.state.loadError, isNull);
        expect(dashboard.state.isLoadingDrafts, isFalse);
        expect(await local.loadDrafts(), hasLength(12));
      },
    );
  }

  test(
    'operation read failure becomes an error and Retry restores the list',
    () async {
      final failing = _FailingOperations(database: database);
      final dashboard = controller(selectedLocal: failing);
      await dashboard.restoreOperation();
      expect(dashboard.state.loadError, isNotNull);
      expect(dashboard.state.isLoadingDrafts, isFalse);
      expect(dashboard.state.isSwitching, isFalse);
      failing.fail = false;
      await dashboard.restoreOperation();
      expect(dashboard.state.loadError, isNull);
      expect(dashboard.state.drafts, hasLength(6));
    },
  );

  test(
    'missing payload becomes an error; retry recovers without replacing records',
    () async {
      final dashboard = controller();
      await dashboard.restoreOperation();
      final before = dashboard.state.drafts;
      final db = await database.database;
      final row = (await db.query(
        'certification_v2_drafts',
        columns: ['payload_json'],
        where: 'client_item_id = ?',
        whereArgs: ['op-a-DRAFT'],
      )).single;
      final reference = jsonDecode(
        row['payload_json'] as String,
      )['__copramis_payload_v1'];
      final file = File('${db.path}.payloads/${reference['file']}');
      final unavailable = await file.rename('${file.path}.unavailable');
      await dashboard.restoreOperation();
      expect(dashboard.state.loadError, isNotNull);
      expect(dashboard.state.drafts, before);
      expect(
        (await db.rawQuery(
          'SELECT COUNT(*) AS n FROM certification_v2_drafts',
        )).single['n'],
        12,
      );
      await unavailable.rename(file.path);
      await dashboard.restoreOperation();
      expect(dashboard.state.loadError, isNull);
      expect(dashboard.state.drafts, before);
    },
  );

  for (final showError in [false, true]) {
    testWidgets(
      showError
          ? 'load error shows Retry rather than an empty list'
          : 'missing selection asks for an operation',
      (tester) async {
        var retried = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CertificationDraftList(
                isLoading: false,
                drafts: const [],
                operation: null,
                isReady: false,
                loadError: showError
                    ? 'Could not load saved applications. Please try again.'
                    : null,
                onRefresh: () async {
                  retried = true;
                },
                onView: (_) {},
                onEdit: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (showError) {
          expect(find.text('Select an operation'), findsNothing);
          await tester.tap(find.text('Retry'));
          expect(retried, isTrue);
        } else {
          expect(
            find.text('Select an operation to view saved applications.'),
            findsOneWidget,
          );
          expect(find.text('Retry'), findsNothing);
        }
      },
    );
  }
}

class _FailingOperations extends CertificationV2LocalRepository {
  _FailingOperations({required super.database});
  bool fail = true;
  @override
  Future<List<OfflineOperation>> loadOperations() {
    if (fail) throw StateError('simulated database read failure');
    return super.loadOperations();
  }
}
