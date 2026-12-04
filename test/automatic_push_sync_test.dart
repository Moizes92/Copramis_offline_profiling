import 'dart:convert';

import 'package:copramis_tool/app/core/services/sync/automatic_push_sync.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workmanager/workmanager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final platform = _Scheduler();
  final previous = WorkmanagerPlatform.instance;
  setUp(() {
    WorkmanagerPlatform.instance = platform;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    platform.requests.clear();
    platform.cancelled.clear();
    final claims = base64Url.encode(utf8.encode('{"sub":"user-1"}'));
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'e30.$claims.signature',
      'device_logged_in': 'true',
      'active_local_user_id': 'user-1',
      'active_local_workspace': 'workspace-1',
      'selected_certification_operation_id_user-1': 'op-1',
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    WorkmanagerPlatform.instance = previous;
  });

  test(
    'schedules durable network-constrained work scoped to account and operation',
    () async {
      await AutomaticPushSync.schedule();
      final periodic = platform.requests[0];
      final once = platform.requests[1];
      expect(periodic['frequency'], const Duration(minutes: 15));
      expect(periodic['policy'], ExistingPeriodicWorkPolicy.keep);
      expect(once['policy'], ExistingWorkPolicy.keep);
      expect(once['input'], {'workspace': 'workspace-1', 'operation': 'op-1'});
      for (final request in platform.requests) {
        expect(
          (request['constraints'] as Constraints).networkType,
          NetworkType.connected,
        );
        expect(request['backoff'], BackoffPolicy.exponential);
      }
      await AutomaticPushSync.schedule();
      expect(platform.requests[2]['name'], periodic['name']);
      expect(platform.requests[3]['name'], once['name']);
    },
  );

  test(
    'logged-out devices do not schedule uploads and logout cancels tagged work',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      await AutomaticPushSync.schedule();
      expect(platform.requests, isEmpty);
      await AutomaticPushSync.cancel();
      expect(platform.cancelled, ['copramis.automatic.push']);
    },
  );

  test('Android scheduling is not enabled on other platforms', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await AutomaticPushSync.schedule();
    expect(platform.requests, isEmpty);
  });

  test(
    'idle sessions retain periodic fallback without waking another engine',
    () async {
      await AutomaticPushSync.schedule(enqueueNow: false);
      expect(platform.requests, hasLength(1));
      expect(
        platform.requests.single['frequency'],
        const Duration(minutes: 15),
      );
    },
  );
}

class _Scheduler extends WorkmanagerPlatform {
  final requests = <Map<String, dynamic>>[];
  final cancelled = <String>[];

  @override
  Future<void> initialize(
    Function callbackDispatcher, {
    bool isInDebugMode = false,
  }) async {}

  @override
  Future<void> registerOneOffTask(
    String uniqueName,
    String taskName, {
    Map<String, dynamic>? inputData,
    Duration? initialDelay,
    Constraints? constraints,
    ExistingWorkPolicy? existingWorkPolicy,
    BackoffPolicy? backoffPolicy,
    Duration? backoffPolicyDelay,
    String? tag,
    OutOfQuotaPolicy? outOfQuotaPolicy,
    ForegroundServiceConfig? foregroundServiceConfig,
  }) async {
    requests.add({
      'name': uniqueName,
      'input': inputData,
      'constraints': constraints,
      'policy': existingWorkPolicy,
      'backoff': backoffPolicy,
    });
  }

  @override
  Future<void> registerPeriodicTask(
    String uniqueName,
    String taskName, {
    Duration? frequency,
    Duration? flexInterval,
    Map<String, dynamic>? inputData,
    Duration? initialDelay,
    Constraints? constraints,
    ExistingPeriodicWorkPolicy? existingWorkPolicy,
    BackoffPolicy? backoffPolicy,
    Duration? backoffPolicyDelay,
    String? tag,
    ForegroundServiceConfig? foregroundServiceConfig,
  }) async {
    requests.add({
      'name': uniqueName,
      'frequency': frequency,
      'constraints': constraints,
      'policy': existingWorkPolicy,
      'backoff': backoffPolicy,
    });
  }

  @override
  Future<void> cancelByTag(String tag) async {
    cancelled.add(tag);
  }
}
