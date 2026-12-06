import 'dart:convert';

import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/providers/app_info_provider.dart';
import 'package:copramis_tool/app/core/providers/internet_status_stream_provider.dart';
import 'package:copramis_tool/app/core/providers/sync_providers.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_upload_providers.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_sync_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_upload_repository.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_list.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_fab.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_operation_selector.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_shell.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_sync_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    dotenv.testLoad(
      fileInput: '''
ENVIRONMENT=development
DEV_BASE_URL=https://example.test
''',
    );
    EnvironmentConfig.setActiveAuthRealm('backoffice');
    final claims = base64Url
        .encode(utf8.encode(jsonEncode({'sub': 'staff-1'})))
        .replaceAll('=', '');
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'e30.$claims.signature',
    });
  });

  tearDown(() {
    EnvironmentConfig.setActiveAuthRealm('portal');
    dotenv.clean();
  });

  for (final realm in ['backoffice', 'portal']) {
    test(
      '$realm pulls v2 references and uploads through its own routes',
      () async {
        EnvironmentConfig.setActiveAuthRealm(realm);
        final requests = <http.Request>[];
        final local = _MemoryReferences();
        final operation = _operation(OfflineRegistrationType.warehouseOwner);
        final client = MockClient((request) async {
          requests.add(request);
          expect(request.headers['Authorization'], startsWith('Bearer '));
          expect(request.headers['X-User-Id'], 'staff-1');
          if (request.url.path.endsWith('/sync/operations')) {
            return http.Response(jsonEncode([operation.toJson()]), 200);
          }
          if (request.method == 'POST') {
            expect(jsonDecode(request.body)['clientBatchId'], 'client-1');
            return http.Response('{"id":"batch-1"}', 202);
          }
          return http.Response('{}', 200);
        });
        final sync = CertificationV2SyncRepository(
          client: client,
          localRepository: local,
        );
        final operations = await sync.loadOperations();
        expect(operations.single.id, operation.id);
        expect(local.operations.single.id, operation.id);
        await sync.syncOperation(operation);
        expect(
          local.references.keys,
          containsAll([
            'field-specs',
            'crops',
            'locations',
            'amcos',
            'documents',
            'warehouse-activities',
          ]),
        );
        final upload = CertificationV2UploadRepository(client: client);
        await upload.submitProducer({'clientBatchId': 'client-1', 'items': []});
        await upload.submitWarehouse({
          'clientBatchId': 'client-1',
          'items': [],
        });
        await upload.status('batch-1');

        final base = '/certification/$realm/api/v2/offline';
        expect(requests.map((request) => request.url.path), [
          '$base/sync/operations',
          '$base/sync/field-specs',
          '$base/sync/crops',
          '$base/sync/locations',
          '$base/sync/amcos',
          '$base/sync/documents',
          '$base/sync/warehouse/activities',
          '$base/uploads/producer',
          '$base/uploads/warehouse',
          '$base/uploads/batch-1',
        ]);
        for (final request in requests.where(
          (r) => [
            'field-specs',
            'crops',
            'locations',
          ].contains(r.url.path.split('/').last),
        )) {
          expect(request.url.queryParameters['operationId'], operation.id);
        }
        client.close();
      },
    );
  }

  test(
    'unassigned staff gets an empty operation list without a v1 agent lookup',
    () async {
      final client = MockClient((request) async {
        expect(
          request.url.path,
          '/certification/backoffice/api/v2/offline/sync/operations',
        );
        return http.Response('[]', 200);
      });
      final local = _MemoryReferences();
      final sync = CertificationV2SyncRepository(
        client: client,
        localRepository: local,
      );
      expect(await sync.loadOperations(), isEmpty);
      expect(local.operations, isEmpty);
      client.close();
    },
  );

  for (final realm in ['backoffice', 'portal']) {
    for (final type in OfflineRegistrationType.values) {
      testWidgets('$realm opens ${type.name} from the v2 dashboard', (
        tester,
      ) async {
        EnvironmentConfig.setActiveAuthRealm(realm);
        final operation = _operation(type);
        OfflineOperation? opened;
        Future<void> pull() async {}
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              hasInternetConnectionProvider.overrideWithValue(false),
              agentNameProvider.overrideWith((ref) async => 'Test Staff'),
              appVersionProvider.overrideWithValue('1.0.0'),
              certificationV2ReadyDraftCountProvider(
                operation.id,
              ).overrideWith((ref) async => 0),
              certificationV2DashboardCountsProvider(operation.id).overrideWith(
                (ref) async => const CertificationV2DashboardCounts(
                  pending: 4,
                  synced: 5,
                  failed: 6,
                ),
              ),
            ],
            child: MaterialApp(
              home: DashboardShell(
                operation: operation,
                certificationReady: true,
                openingRegistration: false,
                loadingDrafts: false,
                switchingOperation: false,
                drafts: const [],
                onShowOperationSync: () async {},
                onPullCertificationData: pull,
                onOpenRegistration: (value) async => opened = value,
                onRefreshDrafts: () async {},
                onViewDraft: (_) {},
                onEditDraft: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(DashboardOperationSelector), findsOneWidget);
        expect(find.byType(CertificationDraftList), findsOneWidget);
        expect(find.text('4'), findsOneWidget);
        expect(find.text('5'), findsOneWidget);
        expect(find.text('6'), findsOneWidget);
        expect(
          tester
              .widget<DashboardSyncSection>(find.byType(DashboardSyncSection))
              .onPullCertificationData,
          same(pull),
        );
        expect(
          find.byTooltip('Switch workspace'),
          realm == 'backoffice' ? findsOneWidget : findsNothing,
        );
        await tester.tap(
          find.text(
            type == OfflineRegistrationType.producer
                ? 'Register Producer'
                : 'Register Warehouse Owner',
          ),
        );
        expect(opened, same(operation));
        await tester.tap(find.byIcon(Icons.menu));
        await tester.pumpAndSettle();
        expect(find.text('Sync operations'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  testWidgets('staff without a ready operation can open operation sync', (
    tester,
  ) async {
    var syncOpened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: DashboardFab(
            operation: null,
            certificationReady: false,
            openingRegistration: false,
            onShowOperationSync: () => syncOpened = true,
            onOpenRegistration: (_) =>
                fail('An operation must be synced first'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Sync operation'));
    expect(syncOpened, isTrue);
  });
}

OfflineOperation _operation(OfflineRegistrationType type) => OfflineOperation(
  id: 'operation-1',
  code: 'STAFF',
  name: 'Staff registration',
  registrationType: type,
  operationType: OfflineOperationType.staff,
  wardIds: const [],
  wardNames: const [],
  status: 'ACTIVE',
);

class _MemoryReferences extends CertificationV2LocalRepository {
  List<OfflineOperation> operations = [];
  final references = <String, dynamic>{};

  @override
  Future<void> saveOperations(List<OfflineOperation> values) async =>
      operations = values;

  @override
  Future<void> saveReferenceData({
    required String operationId,
    required String kind,
    required dynamic payload,
  }) async => references[kind] = payload;
}
