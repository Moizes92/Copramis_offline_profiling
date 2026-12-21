import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:copramis_tool/app/core/config/environment_config.dart';

import '../models/offline_operation.dart';
import '../providers/certification_v2_state.dart';
import '../providers/certification_v2_correction_sync_state.dart';
import 'certification_v2_local_repository.dart';
import 'certification_v2_sync_repository.dart';
import 'certification_v2_upload_repository.dart';
import 'certification_v2_sync_lock.dart';

/// Downloads only. Corrections cannot become uploadable until edited and saved.
class CertificationV2CorrectionSync {
  CertificationV2CorrectionSync({
    CertificationV2LocalRepository? local,
    CertificationV2SyncRepository? sync,
    CertificationV2UploadRepository? api,
  }) : _local = local ?? CertificationV2LocalRepository(),
       _sync = sync ?? CertificationV2SyncRepository(),
       _api = api ?? CertificationV2UploadRepository();

  final CertificationV2LocalRepository _local;
  final CertificationV2SyncRepository _sync;
  final CertificationV2UploadRepository _api;
  static final Map<String, Future<void>> _running = {};

  Future<void> refresh({String? operationId}) {
    if (!EnvironmentConfig.correctionsEnabled) {
      resetCorrectionSyncStatus();
      return Future<void>.value();
    }
    final workspace = _local.activeWorkspaceId;
    if (workspace == null) return Future<void>.value();
    // Coalesce overlapping login and manual refreshes.
    final key = '$workspace|${operationId ?? '*'}';
    return _running.putIfAbsent(key, () {
      final request = Object();
      Object? partialFailure;
      correctionSyncStatus.value = CorrectionSyncStatus(
        phase: CorrectionSyncPhase.loading,
        workspaceId: workspace,
        request: request,
      );
      void finish(Object? error) {
        // A logout, dismissal or newer request must not revive old UI state.
        if (_local.activeWorkspaceId != workspace ||
            !identical(correctionSyncStatus.value.request, request)) {
          return;
        }
        final timedOut =
            error is TimeoutException ||
            (error is CertificationV2SyncException && error.statusCode == 408);
        correctionSyncStatus.value = error == null
            ? const CorrectionSyncStatus()
            : CorrectionSyncStatus(
                phase: CorrectionSyncPhase.failed,
                workspaceId: workspace,
                request: request,
                message: timedOut
                    ? 'The server took too long to respond. Saved offline data is still available.'
                    : 'Saved offline data is still available. Check your connection and retry.',
              );
      }

      return CertificationV2SyncLock.run(() async {
            void checkScope() {
              if (_local.activeWorkspaceId != workspace) {
                throw StateError('Account changed during correction sync');
              }
            }

            checkScope();
            final previouslySaved =
                (await _local.pendingCorrectionAcknowledgements())
                    .map((item) => item['id'])
                    .toSet();
            final completedOperations = <String>{};
            try {
              final operations = await _sync.loadOperations();
              checkScope();
              for (final operation in operations) {
                if (operationId != null && operation.id != operationId) {
                  continue;
                }
                if (operation.pendingCorrectionCount == 0) continue;
                try {
                  await _download(operation, checkScope);
                  completedOperations.add(operation.id);
                } catch (error) {
                  checkScope();
                  partialFailure ??= error;
                  debugPrint(
                    '[CertificationV2] Correction download deferred: $error',
                  );
                }
              }
            } finally {
              // A failed count/list request must not prevent durable ACK retries.
              checkScope();
              final pending = (await _local.pendingCorrectionAcknowledgements())
                  .where(
                    (item) =>
                        previouslySaved.contains(item['id']) ||
                        completedOperations.contains(item['operation_id']),
                  )
                  .toList();
              if (pending.isNotEmpty) {
                checkScope();
                try {
                  final responses = await _api.acknowledgeCorrections(
                    pending.map((item) => item['id'] as String).toList(),
                  );
                  checkScope();
                  for (final response in responses) {
                    checkScope();
                    await _local.recordCorrectionAcknowledgement(response);
                  }
                } catch (error) {
                  checkScope();
                  partialFailure ??= error;
                  debugPrint(
                    '[CertificationV2] Correction acknowledgement deferred: $error',
                  );
                }
              }
              checkScope();
              notifyCertificationDraftStatusChanged();
            }
          })
          .then<void>(
            (_) {
              finish(partialFailure);
            },
            onError: (Object error, StackTrace stack) {
              finish(error);
              Error.throwWithStackTrace(error, stack);
            },
          )
          .whenComplete(() {
            _running.remove(key);
          });
    });
  }

  Future<void> _download(
    OfflineOperation operation,
    void Function() checkScope,
  ) async {
    // ACKs reorder the server's awaiting/delivered list. Finish reading pages
    // before acknowledging anything; repeated downloads are idempotent locally.
    final downloaded = <Map<String, dynamic>>[];
    for (var page = 0; ; page++) {
      checkScope();
      final response = await _api.corrections(operation.id, page: page);
      checkScope();
      final content = response['content'];
      if (content is! List) {
        throw const FormatException('Missing correction page content');
      }
      downloaded.addAll(
        content.map((value) => Map<String, dynamic>.from(value as Map)),
      );
      final metadata = response['page'];
      final pages =
          response['totalPages'] ??
          (metadata is Map ? metadata['totalPages'] : null);
      if (response['last'] == true ||
          content.isEmpty ||
          (pages is num && page + 1 >= pages)) {
        break;
      }
    }
    for (final correction in downloaded) {
      checkScope();
      await _local.importCorrection(
        operation: operation,
        correction: correction,
      );
    }
  }
}
