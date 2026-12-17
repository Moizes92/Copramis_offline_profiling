import 'dart:convert';
import 'dart:io';

import 'package:sqflite/sqflite.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/certification_draft_action.dart';

import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_upload_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_state.dart';
import 'package:uuid/uuid.dart';

import 'certification_v2_sync_lock.dart';

class CertificationV2UploadQueue {
  CertificationV2UploadQueue({
    CertificationV2LocalRepository? local,
    CertificationV2UploadRepository? upload,
    this.pollAttempts = 15,
    this.pollInterval = const Duration(seconds: 2),
  }) : _local = local ?? CertificationV2LocalRepository(),
       _upload = upload ?? CertificationV2UploadRepository();

  final CertificationV2LocalRepository _local;
  final CertificationV2UploadRepository _upload;
  final int pollAttempts;
  final Duration pollInterval;

  Future<T> _exclusive<T>(Future<T> Function() action) {
    final workspace = _local.activeWorkspaceId;
    return CertificationV2SyncLock.run(() {
      if (workspace != _local.activeWorkspaceId) {
        throw StateError('Account changed before upload');
      }
      return action();
    });
  }

  Future<CertificationV2QueueResult> pushReadyDrafts({
    required String operationId,
  }) => _exclusive(() => _push(operationId));

  /// A card action is scoped to this draft (or its original immutable batch).
  /// Re-read under the shared lock so stale menus cannot replay a synced item.
  Future<CertificationV2QueueResult> runDraftAction({
    required String operationId,
    required String clientItemId,
  }) => _exclusive(() async {
    final drafts = await _local.loadDrafts(operationId: operationId);
    final matches = drafts.where(
      (draft) => draft['client_item_id'] == clientItemId,
    );
    if (matches.isEmpty) {
      return const CertificationV2QueueResult(
        message: 'This application is no longer on this device.',
      );
    }
    final status = '${matches.first['status']}';
    if (status == 'APPLIED' || status == 'NEEDS_REVIEW') {
      return const CertificationV2QueueResult(
        message: 'This application is already synced.',
      );
    }
    if (certificationDraftSyncActionLabel(status) == null) {
      return const CertificationV2QueueResult(
        message:
            'Open this application to complete or correct it before uploading.',
      );
    }
    final saved = await _local.uploadForDraft(
      operationId: operationId,
      clientItemId: clientItemId,
    );
    final batchId = saved?['batch_id']?.toString();
    if (batchId != null && batchId.isNotEmpty && status != 'READY_TO_SYNC') {
      try {
        final response = await _upload.status(batchId);
        await _storeResponse(saved!, response);
        return const CertificationV2QueueResult(
          message: 'Server status refreshed.',
        );
      } catch (error) {
        await _refreshMessage(saved!, _saved(saved), error);
        return const CertificationV2QueueResult(
          failed: 1,
          message: 'Could not refresh status. Open View details for the issue.',
        );
      }
    }
    if (const [
      'PENDING',
      'CLASSIFIED',
      'WAITING_FOR_ACCOUNT',
      'FAILED',
    ].contains(status)) {
      return const CertificationV2QueueResult(
        blocked: 1,
        message:
            'No saved server batch reference was found. Ask support to check this application before uploading again.',
      );
    }
    if (const ['AWAITING_CONFIRMATION', 'UPLOAD_BLOCKED'].contains(status) &&
        (saved == null || (_saved(saved)['_request'] as Map?) == null)) {
      return const CertificationV2QueueResult(
        blocked: 1,
        message:
            'The original upload reference is missing. Ask support to check receipt before uploading again.',
      );
    }
    return _push(operationId, clientItemId: clientItemId);
  });

  Future<CertificationV2QueueResult> _push(
    String operationId, {
    String? clientItemId,
  }) async {
    var submitted = 0;
    var failed = 0;
    var blocked = 0;
    var corrections = 0;
    var checked = 0;
    String? message;
    final attemptedIds = <String>{};
    final checkedBatches = <String>{};

    if (clientItemId == null) {
      final candidates = await _local.pushableDrafts(operationId: operationId);
      for (final draft in candidates) {
        if (const [
          'READY_TO_SYNC',
          'REJECTED',
          'NEEDS_CORRECTION',
        ].contains(draft['status'])) {
          continue;
        }
        final saved = await _local.uploadForDraft(
          operationId: operationId,
          clientItemId: draft['client_item_id'] as String,
        );
        if (saved == null) continue;
        final batchId = saved['batch_id']?.toString();
        if (batchId == null ||
            batchId.isEmpty ||
            !checkedBatches.add(batchId)) {
          continue;
        }
        final envelope = _saved(saved);
        final savedItems =
            (envelope['_request'] as Map?)?['items'] ?? envelope['items'];
        final relatedIds = (savedItems as List? ?? const [])
            .whereType<Map>()
            .map((item) => item['clientItemId'])
            .toSet();
        final related = candidates
            .where(
              (item) =>
                  !const [
                    'READY_TO_SYNC',
                    'REJECTED',
                    'NEEDS_CORRECTION',
                  ].contains(item['status']) &&
                  (item['client_batch_id'] == saved['client_batch_id'] ||
                      relatedIds.contains(item['client_item_id']) ||
                      item['client_item_id'] == draft['client_item_id']),
            )
            .toList();
        attemptedIds.addAll(
          related.map((item) => item['client_item_id'] as String),
        );
        try {
          final response = await _upload.status(batchId);
          await _storeResponse(saved, response);
          checked += related.length;
        } catch (error) {
          await _refreshMessage(saved, _saved(saved), error);
          failed += related.length;
        }
      }
    }

    Future<void> send(Map<String, dynamic> saved) async {
      final request = _saved(saved)['_request'] as Map?;
      if (request == null) return;
      final count = (request['items'] as List).length;
      attemptedIds.addAll(
        (request['items'] as List).whereType<Map>().map(
          (item) => '${item['clientItemId']}',
        ),
      );
      try {
        await _sendSaved(saved);
        submitted += count;
      } on CertificationV2UploadException catch (error) {
        final detail =
            _safeMessage(error.body) ??
            'Upload request returned HTTP ${error.statusCode}.';
        final changed =
            detail.contains('CLIENT_BATCH_CHANGED') ||
            detail.contains('ITEM_ALREADY_APPLIED');
        if (error.statusCode == 400 || changed) {
          corrections += count;
          await _setRequestStatus(saved, 'NEEDS_CORRECTION', detail);
          await _save(saved, 'LOCAL_REJECTED');
        } else if (error.statusCode == 409 ||
            error.statusCode == 401 ||
            error.statusCode == 403) {
          blocked += count;
          message ??= detail;
          // Preserve this request for a deliberate retry after access or
          // operation restrictions are resolved. Do not create a new batch.
          await _setRequestStatus(saved, 'UPLOAD_BLOCKED', detail);
          await _save(saved, 'UPLOAD_BLOCKED');
        } else {
          failed += count;
          await _setRequestStatus(
            saved,
            'AWAITING_CONFIRMATION',
            'Receipt could not be confirmed. Press Push Data to check using '
                'the same upload reference. $detail',
          );
        }
      } on DatabaseException {
        rethrow;
      } on FileSystemException {
        rethrow;
      } catch (error) {
        failed += count;
        await _setRequestStatus(
          saved,
          'AWAITING_CONFIRMATION',
          'Receipt could not be confirmed. Press Push Data to check using '
              'the same upload reference. $error',
        );
      }
    }

    // Recover only this operation's uncertain requests. Background checks never
    // replay POSTs; accepted batches are always checked by their server ID.
    for (final saved in await _local.pendingUploads(operationId: operationId)) {
      final requestItems =
          (_saved(saved)['_request'] as Map?)?['items'] as List? ?? const [];
      if (saved['operation_id'] == operationId &&
          saved['batch_id'] == null &&
          (clientItemId == null ||
              requestItems.whereType<Map>().any(
                (item) => item['clientItemId'] == clientItemId,
              ))) {
        // Resolve uncertain receipt before replaying the potentially large POST.
        attemptedIds.addAll(
          requestItems.whereType<Map>().map(
            (item) => '${item['clientItemId']}',
          ),
        );
        try {
          final receipt = await _upload.lookupByClientBatchId(
            saved['client_batch_id'] as String,
          );
          if (receipt == null) {
            await send(saved);
          } else {
            final batchId = receipt['id']?.toString();
            if (batchId == null || batchId.isEmpty) {
              throw const FormatException(
                'Lookup response did not include a batch ID',
              );
            }
            await _local.recordUploadReceipt(
              clientBatchId: saved['client_batch_id'] as String,
              batchId: batchId,
              status: 'RECEIVED',
            );
            await _storeResponse({...saved, 'batch_id': batchId}, receipt);
            checked += requestItems.length;
          }
        } on DatabaseException {
          rethrow;
        } on FileSystemException {
          rethrow;
        } catch (error) {
          failed += requestItems.length;
          await _setRequestStatus(
            saved,
            'AWAITING_CONFIRMATION',
            'Could not check upload receipt. No upload was resent. '
                'Press Retry confirmation or Push Data to check again. $error',
          );
        }
      }
    }
    final groups = <String, List<Map<String, dynamic>>>{};
    final draftsToHandle = clientItemId != null
        ? await _local.readyDrafts(operationId: operationId)
        : await _local.pushableDrafts(operationId: operationId);
    for (final draft in draftsToHandle) {
      if (clientItemId != null && draft['client_item_id'] != clientItemId) {
        continue;
      }
      if (attemptedIds.contains(draft['client_item_id'])) continue;
      if (const [
        'PENDING',
        'CLASSIFIED',
        'WAITING_FOR_ACCOUNT',
        'FAILED',
        'AWAITING_CONFIRMATION',
        'UPLOAD_BLOCKED',
      ].contains(draft['status'])) {
        blocked++;
        message ??=
            'Some applications have no recoverable upload reference. Open View details for the issue.';
        await _local.updateDraftMessage(
          draft['client_item_id'] as String,
          'The saved upload reference could not be found. Ask support to check the server record before uploading again.',
        );
        continue;
      }
      if (!const ['READY_TO_SYNC', 'RETRY'].contains(draft['status'])) continue;
      final payload = draft['payload'] as Map<String, dynamic>;
      final party = payload['party'];
      if (clientItemId != null &&
          draft['registration_type'] == 'WAREHOUSE_OWNER' &&
          party is Map &&
          (party['tinNumber']?.toString().trim() ?? '').isEmpty) {
        await _local.updateDraftStatus(
          draft['client_item_id'] as String,
          'NEEDS_CORRECTION',
          errorDetail: 'Add the TIN number to the warehouse owner profile.',
        );
        corrections++;
        continue;
      }
      groups.putIfAbsent('${draft['registration_type']}', () => []).add(draft);
    }
    for (final drafts in groups.values) {
      final body = <String, dynamic>{
        'clientBatchId': const Uuid().v4(),
        'operationId': operationId,
        'items': [
          for (var i = 0; i < drafts.length; i++)
            {
              ...(drafts[i]['payload'] as Map<String, dynamic>),
              'clientItemId': drafts[i]['client_item_id'],
              'sequenceNo': i + 1,
            },
        ],
      };
      final type = drafts.first['registration_type'] as String;
      await _local.prepareUpload(body: body, registrationType: type);
      notifyCertificationDraftStatusChanged();
      await send({
        'client_batch_id': body['clientBatchId'],
        'operation_id': operationId,
        'response_json': jsonEncode({
          '_request': body,
          '_registrationType': type,
        }),
      });
    }
    notifyCertificationDraftStatusChanged();
    return CertificationV2QueueResult(
      submitted: submitted,
      failed: failed,
      blocked: blocked,
      corrections: corrections,
      checked: checked,
      message: message,
    );
  }

  Map<String, dynamic> _saved(Map<String, dynamic> upload) =>
      Map<String, dynamic>.from(
        jsonDecode(upload['response_json'] as String? ?? '{}') as Map,
      );

  String? _safeMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map ? decoded['message']?.toString() : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _setRequestStatus(
    Map<String, dynamic> saved,
    String status,
    String message,
  ) async {
    final request = _saved(saved)['_request'] as Map?;
    for (final item in request?['items'] as List? ?? const []) {
      await _local.updateDraftStatus(
        '${item['clientItemId']}',
        status,
        errorDetail: message,
      );
    }
  }

  Future<void> _save(
    Map<String, dynamic> saved,
    String status, [
    Map<String, dynamic>? response,
  ]) => _local.saveUpload(
    clientBatchId: saved['client_batch_id'] as String,
    operationId: saved['operation_id'] as String,
    batchId: response?['id']?.toString() ?? saved['batch_id']?.toString(),
    status: status,
    response: response,
  );

  Future<void> _storeResponse(
    Map<String, dynamic> saved,
    Map<String, dynamic> response,
  ) async {
    final items = (response['items'] as List? ?? const []).whereType<Map>();
    final returnedIds = items.map((item) => item['clientItemId']).toSet();
    final request = _saved(saved)['_request'] as Map?;
    final missing = (request?['items'] as List? ?? const [])
        .whereType<Map>()
        .where((item) => !returnedIds.contains(item['clientItemId']));
    final followUp =
        missing.isNotEmpty ||
        items.any(
          (item) =>
              item['status'] == 'NEEDS_REVIEW' ||
              item['status'] == 'FAILED' ||
              item['status'] == 'PENDING' ||
              item['status'] == 'CLASSIFIED' ||
              item['status'] == 'WAITING_FOR_ACCOUNT',
        );
    final batchStatus = '${response['status'] ?? 'PROCESSING'}';
    await _save(
      saved,
      followUp && (batchStatus == 'PROCESSED' || batchStatus == 'PARTIAL')
          ? 'FOLLOW_UP'
          : batchStatus,
      response,
    );
    await _applyResponse(saved, response);
    for (final item in missing) {
      await _local.updateDraftMessage(
        '${item['clientItemId']}',
        'The server received this batch but has not returned this registration\'s status yet.',
        clientBatchId: saved['client_batch_id'] as String,
      );
    }
    notifyCertificationDraftStatusChanged();
  }

  Future<void> _sendSaved(Map<String, dynamic> saved) async {
    final envelope = _saved(saved);
    final body = Map<String, dynamic>.from(envelope['_request'] as Map);
    final response = envelope['_registrationType'] == 'PRODUCER'
        ? await _upload.submitProducer(body)
        : await _upload.submitWarehouse(body);
    // Record receipt and item statuses BEFORE polling. Any later GET failure
    // must not escape into the upload-error handler and schedule a new POST.
    final batchId = response['id']?.toString();
    if (batchId == null || batchId.isEmpty) {
      throw const FormatException('Upload response did not include a batch ID');
    }
    await _local.recordUploadReceipt(
      clientBatchId: saved['client_batch_id'] as String,
      batchId: batchId,
      status: 'RECEIVED',
    );
    await _storeResponse(saved, response);
    final accepted = {...saved, 'batch_id': batchId};
    await _poll(accepted, response);
  }

  /// Refresh accepted uploads on dashboard open, resume, reconnect and timer.
  Future<void> pollProcessingBatches() => _exclusive(_pollExistingBatches);

  Future<void> _pollExistingBatches() async {
    for (final saved in await _local.pendingUploads()) {
      final batchId = saved['batch_id']?.toString();
      if (batchId == null || batchId.isEmpty) continue;
      try {
        final response = await _upload.status(batchId);
        await _storeResponse(saved, response);
      } catch (error) {
        await _refreshMessage(saved, _saved(saved), error);
      }
    }
  }

  Future<void> _refreshMessage(
    Map<String, dynamic> saved,
    Map<String, dynamic> response,
    Object error,
  ) async {
    for (final item
        in (response['items'] as List? ?? const []).whereType<Map>()) {
      final id = item['clientItemId']?.toString();
      if (id == null) continue;
      final serverMessage = item['errorDetail']?.toString();
      await _local.updateDraftMessage(
        id,
        '${serverMessage == null || serverMessage.isEmpty ? '' : '$serverMessage\n'}'
        'Could not refresh server status; showing the last confirmed status. $error',
        clientBatchId: saved['client_batch_id'] as String,
      );
    }
    notifyCertificationDraftStatusChanged();
  }

  Future<void> _poll(
    Map<String, dynamic> saved,
    Map<String, dynamic> response,
  ) async {
    for (var attempt = 0; attempt < pollAttempts; attempt++) {
      if (const [
        'PROCESSED',
        'PARTIAL',
        'FAILED',
      ].contains(response['status'])) {
        return;
      }
      await Future<void>.delayed(pollInterval);
      try {
        final next = await _upload.status(saved['batch_id'] as String);
        await _storeResponse(saved, next);
        response = next;
      } catch (error) {
        await _refreshMessage(saved, response, error);
        return;
      }
    }
  }

  Future<void> _applyResponse(
    Map<String, dynamic> saved,
    Map<String, dynamic> response,
  ) async {
    // Use each item's actual status. A batch outcome must not manufacture a
    // FAILED status for an item that the server still reports as PENDING.
    for (final item
        in (response['items'] as List? ?? const []).whereType<Map>()) {
      final id = item['clientItemId']?.toString();
      final status = item['status']?.toString();
      if (id == null || status == null || status.isEmpty) continue;
      if (item['supersededByItemId'] != null ||
          item['correctionStatus'] == 'RESUBMITTED') {
        continue;
      }
      await _local.updateServerDraftStatus(
        id,
        status,
        clientBatchId: saved['client_batch_id'] as String,
        errorDetail: item['errorDetail']?.toString(),
      );
    }
  }
}

class CertificationV2QueueResult {
  const CertificationV2QueueResult({
    this.submitted = 0,
    this.failed = 0,
    this.blocked = 0,
    this.corrections = 0,
    this.checked = 0,
    this.message,
  });
  final int submitted;
  final int failed;
  final int blocked;
  final int corrections;
  final int checked;
  final String? message;
}
