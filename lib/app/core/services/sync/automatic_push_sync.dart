import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../../../features/certification_offline_v2/providers/certification_v2_state.dart';
import '../../../features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import '../../../features/certification_offline_v2/repositories/certification_v2_upload_queue.dart';
import '../../../features/certification_offline_v2/repositories/certification_v2_upload_repository.dart';
import '../../config/environment_config.dart';
import '../database/database_service.dart';
import '../database/local_account_workspace_service.dart';
import '../storage/secure_storage_service.dart';
import 'upload_lease.dart';

const _task = 'copramis.certification.push';
const _tag = 'copramis.automatic.push';

@pragma('vm:entry-point')
void automaticPushDispatcher() {
  Workmanager().executeTask((task, input) async {
    if (task != _task) return true;
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await EnvironmentConfig.load();
      final storage = SecureStorageService();
      if (!await storage.isDeviceLoggedIn() ||
          await storage.getAccessToken() == null) {
        return true;
      }
      // One-off work belongs to the session that queued it. Periodic work
      // discovers the current session, never a previously logged-out account.
      if (input?['workspace'] != null &&
          input!['workspace'] != await storage.getActiveLocalWorkspace()) {
        return true;
      }
      final workspace = await storage.getActiveLocalWorkspace();
      final user = await storage.getActiveLocalUserId();
      final realm = await storage.getActiveAuthRealm();
      if (workspace == null ||
          user == null ||
          realm == null ||
          workspace !=
              LocalAccountWorkspaceService.workspaceIdFor(
                userId: user,
                realm: realm,
                environment: EnvironmentConfig.current,
              )) {
        return true;
      }
      // Headless startup must not rewrite saved session/account keys while an
      // interactive login or logout may be changing them in another engine.
      EnvironmentConfig.setActiveAuthRealm(realm);
      await DatabaseService().activateWorkspace(workspace);
      return await runAutomaticPush(
        expectedOperation: input?['operation'] as String?,
      );
    } on UploadBusyException {
      return false;
    } on SyncContextChanged {
      return true;
    } catch (error) {
      debugPrint('[AutoPush] Background attempt deferred: $error');
      return false;
    } finally {
      await DatabaseService().close();
    }
  });
}

class SyncContextChanged implements Exception {}

/// UI-free entry point shared by foreground triggers and the Android worker.
Future<bool> runAutomaticPush({String? expectedOperation}) async {
  final storage = SecureStorageService();
  final workspace = await storage.getActiveLocalWorkspace();
  final user = await storage.getActiveLocalUserId();
  final realm = await storage.getActiveAuthRealm();
  final operation = await storage.getSelectedCertificationOperationId();
  if (workspace == null ||
      user == null ||
      realm == null ||
      !await storage.isDeviceLoggedIn() ||
      await storage.getAccessToken() == null ||
      DatabaseService().activeWorkspaceId != workspace) {
    return true;
  }
  if (expectedOperation != null && expectedOperation != operation) return true;

  Future<void> validate() async {
    if (!await storage.isDeviceLoggedIn() ||
        await storage.getActiveLocalWorkspace() != workspace ||
        await storage.getActiveLocalUserId() != user ||
        await storage.getUserId() != user ||
        await storage.getActiveAuthRealm() != realm ||
        await storage.getSelectedCertificationOperationId() != operation ||
        DatabaseService().activeWorkspaceId != workspace) {
      throw SyncContextChanged();
    }
  }

  await validate();
  final queue = CertificationV2UploadQueue(
    upload: CertificationV2UploadRepository(validateContext: validate),
    validateContext: validate,
    // Poll once per scheduled pass, rather than holding a worker in a loop.
    pollAttempts: 0,
  );
  try {
    if (operation == null || operation.isEmpty) {
      await queue.pollProcessingBatches();
      return true;
    }
    final result = await queue.pushReadyDrafts(
      operationId: operation,
      automatic: true,
    );
    await validate();
    final pending = await CertificationV2LocalRepository().pendingUploads();
    return result.failed == 0 &&
        !pending.any(
          (upload) => const [
            'UNCONFIRMED',
            'RECEIVED',
            'PROCESSING',
          ].contains(upload['status']),
        );
  } finally {
    // Background isolates have their own notifier. Foreground also reloads
    // from SQLite on resume, so changes from a closed-app run become visible.
    if (DatabaseService().activeWorkspaceId == workspace &&
        await storage.getActiveLocalWorkspace() == workspace) {
      notifyCertificationDraftStatusChanged();
    }
  }
}

class AutomaticPushSync {
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static Future<void>? _initializing;

  static Future<void> initialize() async {
    if (!supported) return;
    try {
      await (_initializing ??= Workmanager().initialize(
        automaticPushDispatcher,
      ));
    } catch (_) {
      _initializing = null;
      rethrow;
    }
  }

  static Future<void> schedule({bool enqueueNow = true}) async {
    if (!supported) return;
    final storage = SecureStorageService();
    final workspace = await storage.getActiveLocalWorkspace();
    if (workspace == null || !await storage.isDeviceLoggedIn()) return;
    final operation = await storage.getSelectedCertificationOperationId();
    await initialize();
    await Workmanager().registerPeriodicTask(
      '$_tag.periodic',
      _task,
      frequency: const Duration(minutes: 15),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      constraints: Constraints(networkType: NetworkType.connected),
      tag: _tag,
      backoffPolicy: BackoffPolicy.exponential,
      backoffPolicyDelay: const Duration(seconds: 30),
    );
    if (!enqueueNow) return;
    await Workmanager().registerOneOffTask(
      '$_tag.$workspace.${operation ?? 'status'}',
      _task,
      existingWorkPolicy: ExistingWorkPolicy.keep,
      // Give the foreground attempt time to finish before starting another
      // engine. Offline requests still wait durably for a usable network.
      initialDelay: const Duration(seconds: 10),
      inputData: {'workspace': workspace, 'operation': ?operation},
      constraints: Constraints(networkType: NetworkType.connected),
      tag: _tag,
      backoffPolicy: BackoffPolicy.exponential,
      backoffPolicyDelay: const Duration(seconds: 30),
    );
  }

  static Future<void> cancel() async {
    if (!supported) return;
    await initialize();
    await Workmanager().cancelByTag(_tag);
  }
}
