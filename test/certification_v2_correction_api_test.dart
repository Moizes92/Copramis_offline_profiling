import 'dart:convert';

import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_upload_repository.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    dotenv.testLoad(fileInput: 'ENVIRONMENT=development');
    final claims = base64Url.encode(utf8.encode(jsonEncode({'sub': 'agent'})));
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'e30.$claims.signature',
      'active_auth_realm': 'portal',
    });
  });

  for (final realm in ['portal', 'backoffice']) {
    test(
      '$realm acknowledges multiple corrections with one bulk PUT',
      () async {
        EnvironmentConfig.setActiveAuthRealm(realm);
        var requests = 0;
        final api = CertificationV2UploadRepository(
          client: MockClient((request) async {
            requests++;
            expect(request.method, 'PUT');
            expect(
              request.url.path,
              endsWith('/$realm/api/v2/offline/corrections/acknowledgements'),
            );
            expect(request.headers['Content-Type'], 'application/json');
            expect(jsonDecode(request.body), {
              'itemIds': ['one', 'two'],
            });
            return http.Response(
              jsonEncode([
                {'itemId': 'one', 'correctionStatus': 'DELIVERED'},
                {'itemId': 'two', 'correctionStatus': 'DELIVERED'},
              ]),
              200,
            );
          }),
        );
        final results = await api.acknowledgeCorrections(['one', 'two', 'one']);
        expect(results.map((item) => item['itemId']), ['one', 'two']);
        expect(requests, 1);
        expect(await api.acknowledgeCorrections([]), isEmpty);
        expect(requests, 1);
      },
    );
    test(
      '$realm correction API requests JSON and preserves response identities',
      () async {
        EnvironmentConfig.setActiveAuthRealm(realm);
        final requests = <http.Request>[];
        final api = CertificationV2UploadRepository(
          client: MockClient((request) async {
            requests.add(request);
            expect(request.headers['Accept'], 'application/json');
            expect(request.headers['Authorization'], startsWith('Bearer '));
            if (request.method == 'GET') {
              expect(
                request.url.path,
                endsWith('/$realm/api/v2/offline/corrections'),
              );
              expect(request.url.queryParameters, {
                'operationId': 'operation',
                'page': '2',
                'size': '10',
              });
              return http.Response(
                jsonEncode({
                  'content': [
                    {
                      'id': 'server-item',
                      'clientItemId': 'stable-client',
                      'batchId': 'server-batch',
                    },
                  ],
                  'last': true,
                }),
                200,
              );
            }
            expect(request.method, 'PUT');
            expect(
              request.url.path,
              endsWith(
                '/$realm/api/v2/offline/corrections/server-item/acknowledgement',
              ),
            );
            expect(request.body, isEmpty);
            return http.Response(
              jsonEncode({
                'itemId': 'server-item',
                'clientItemId': 'stable-client',
                'operationId': 'operation',
                'correctionStatus': 'DELIVERED',
              }),
              200,
            );
          }),
        );
        final page = await api.corrections('operation', page: 2, size: 10);
        final item = page['content'][0];
        final receipt = await api.acknowledgeCorrection(item['id'] as String);
        expect(receipt['itemId'], 'server-item');
        expect(receipt['clientItemId'], 'stable-client');
        expect(requests, hasLength(2));
      },
    );
  }

  test('failed correction request remains a failure for later retry', () async {
    EnvironmentConfig.setActiveAuthRealm('portal');
    final api = CertificationV2UploadRepository(
      client: MockClient(
        (_) async => http.Response('{"message":"unavailable"}', 503),
      ),
    );
    await expectLater(
      api.corrections('operation'),
      throwsA(
        isA<CertificationV2UploadException>().having(
          (error) => error.statusCode,
          'status',
          503,
        ),
      ),
    );
  });

  test(
    'bulk failures and missing receipts remain retryable failures',
    () async {
      EnvironmentConfig.setActiveAuthRealm('portal');
      final failed = CertificationV2UploadRepository(
        client: MockClient(
          (_) async => http.Response('{"message":"unavailable"}', 503),
        ),
      );
      await expectLater(
        failed.acknowledgeCorrections(['one']),
        throwsA(isA<CertificationV2UploadException>()),
      );
      for (final body in ['[]', '[{"itemId":"other"}]', '{}']) {
        final api = CertificationV2UploadRepository(
          client: MockClient((_) async => http.Response(body, 200)),
        );
        await expectLater(
          api.acknowledgeCorrections(['one']),
          throwsFormatException,
        );
      }
    },
  );
}
