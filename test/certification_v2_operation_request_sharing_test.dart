import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/services/database/database_service.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_sync_repository.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const operation = {
  'id': 'op',
  'code': 'OP',
  'name': 'Operation',
  'registrationType': 'PRODUCER',
  'operationType': 'AGENT',
  'status': 'ACTIVE',
  'pendingCorrectionCount': 2,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late DatabaseService database;
  late CertificationV2LocalRepository local;
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    dotenv.testLoad(fileInput: 'ENVIRONMENT=development');
    EnvironmentConfig.setActiveAuthRealm('portal');
    final claims = base64Url.encode(utf8.encode(jsonEncode({'sub': 'agent'})));
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'e30.$claims.signature',
    });
    directory = await Directory.systemTemp.createTemp('shared_operations_');
    database = DatabaseService.forTesting(databaseDirectory: directory.path);
    await database.activateWorkspace('a' * 64);
    local = CertificationV2LocalRepository(database: database);
  });
  tearDown(() async {
    await database.deactivateWorkspace();
    await directory.delete(recursive: true);
  });

  test(
    'login and picker share one HTTP request and saved operations result',
    () async {
      final entered = Completer<void>();
      final response = Completer<http.Response>();
      var requests = 0;
      final login = CertificationV2SyncRepository(
        localRepository: local,
        client: MockClient((_) {
          requests++;
          entered.complete();
          return response.future;
        }),
      );
      final picker = CertificationV2SyncRepository(
        localRepository: local,
        client: MockClient((_) async {
          requests++;
          return http.Response('[]', 200);
        }),
      );
      final first = login.loadOperations();
      await entered.future;
      final second = picker.loadOperations();
      expect(identical(first, second), isTrue);
      response.complete(http.Response(jsonEncode([operation]), 200));
      final results = await Future.wait([first, second]);
      expect(requests, 1);
      expect(results[0].single.pendingCorrectionCount, 2);
      expect(results[1].single.id, 'op');
      expect((await local.loadOperations()).single.id, 'op');
    },
  );

  test(
    'failed shared request clears so manual retry can fetch again',
    () async {
      final response = Completer<http.Response>();
      var requests = 0;
      final repository = CertificationV2SyncRepository(
        localRepository: local,
        client: MockClient((_) async {
          requests++;
          if (requests == 1) return response.future;
          return http.Response(jsonEncode([operation]), 200);
        }),
      );
      final first = repository.loadOperations();
      final second = repository.loadOperations();
      final failures = Future.wait([
        expectLater(first, throwsA(isA<CertificationV2SyncException>())),
        expectLater(second, throwsA(isA<CertificationV2SyncException>())),
      ]);
      response.complete(http.Response('{"message":"unavailable"}', 503));
      await failures;
      expect(requests, 1);
      expect((await repository.loadOperations()).single.id, 'op');
      expect(requests, 2);
    },
  );

  test('later manual refresh gets fresh correction counts', () async {
    var requests = 0;
    final repository = CertificationV2SyncRepository(
      localRepository: local,
      client: MockClient((_) async {
        requests++;
        return http.Response(
          jsonEncode([
            {...operation, 'pendingCorrectionCount': requests},
          ]),
          200,
        );
      }),
    );
    expect(
      (await repository.loadOperations()).single.pendingCorrectionCount,
      1,
    );
    expect(
      (await repository.loadOperations()).single.pendingCorrectionCount,
      2,
    );
    expect(requests, 2);
  });

  test(
    'different accounts never share pending operations or write stale results',
    () async {
      final response = Completer<http.Response>();
      final entered = Completer<void>();
      final oldRepository = CertificationV2SyncRepository(
        localRepository: local,
        client: MockClient((_) {
          entered.complete();
          return response.future;
        }),
      );
      final first = oldRepository.loadOperations();
      final failure = expectLater(first, throwsStateError);
      await entered.future;
      await database.activateWorkspace('b' * 64);
      final nextRepository = CertificationV2SyncRepository(
        localRepository: local,
        client: MockClient(
          (_) async => http.Response(
            jsonEncode([
              {...operation, 'id': 'next-account-op'},
            ]),
            200,
          ),
        ),
      );
      expect(
        (await nextRepository.loadOperations()).single.id,
        'next-account-op',
      );
      response.complete(http.Response(jsonEncode([operation]), 200));
      await failure;
      expect((await local.loadOperations()).single.id, 'next-account-op');
    },
  );

  test('portal and backoffice requests are not coalesced', () async {
    final response = Completer<http.Response>();
    final entered = Completer<void>();
    final portal = CertificationV2SyncRepository(
      localRepository: local,
      client: MockClient((_) {
        entered.complete();
        return response.future;
      }),
    );
    final first = portal.loadOperations();
    await entered.future;
    EnvironmentConfig.setActiveAuthRealm('backoffice');
    var backofficeRequests = 0;
    final backoffice = CertificationV2SyncRepository(
      localRepository: local,
      client: MockClient((request) async {
        backofficeRequests++;
        expect(request.url.path, contains('/backoffice/'));
        return http.Response(jsonEncode([operation]), 200);
      }),
    );
    await backoffice.loadOperations();
    response.complete(http.Response(jsonEncode([operation]), 200));
    await first;
    expect(backofficeRequests, 1);
  });
}
