import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_upload_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_state.dart';
import 'package:uuid/uuid.dart';

class CertificationV2UploadQueue {
  CertificationV2UploadQueue({
    CertificationV2LocalRepository? local,
    CertificationV2UploadRepository? upload,
  }) : _local = local ?? CertificationV2LocalRepository(),
       _upload = upload ?? CertificationV2UploadRepository();

  final CertificationV2LocalRepository _local;
  final CertificationV2UploadRepository _upload;
  static const _initialPollAttempts = 15;
  static const _initialPollInterval = Duration(seconds: 2);

  /// Uploads eligible records for one explicitly selected operation only.
  /// Polling remains global so batches from other operations can still settle.
  Future<CertificationV2QueueResult> pushReadyDrafts({
    required String operationId,
  }) async {
    await _pollExistingBatches();
    final drafts = await _local.readyDrafts(operationId: operationId);
    if (drafts.isEmpty) return const CertificationV2QueueResult();
    debugPrint(
      '⬆️ [CertificationV2] Starting upload for operation $operationId '
      'with ${drafts.length} ready draft(s)',
    );
    final groups = <String, List<Map<String, dynamic>>>{};
    var corrections = 0;
    for (final draft in drafts) {
      final payload = draft['payload'] as Map<String, dynamic>;
      final party = payload['party'];
      if (draft['registration_type'] == 'WAREHOUSE_OWNER' && party is Map &&
          (party['tinNumber']?.toString().trim() ?? '').isEmpty) {
        await _local.updateDraftStatus(
          draft['client_item_id'] as String,
          'NEEDS_CORRECTION',
          errorDetail: 'Add the TIN number to the warehouse owner profile.',
        );
        corrections++;
        continue;
      }
      final key = '${draft['operation_id']}|${draft['registration_type']}';
      groups.putIfAbsent(key, () => []).add(draft);
    }
    var submitted = 0;
    var failed = 0;
    var blocked = 0;
    String? blockedMessage;
    for (final entries in groups.values) {
      try {
        final response = await _submitGroup(entries);
        submitted += await _applyResponse(entries, response);
      } on CertificationV2UploadException catch (error) {
        if (error.statusCode == 400) {
          final message = _safeMessage(error.body) ?? 'Review the registration details and correct any errors.';
          for (final draft in entries) {
            await _local.updateDraftStatus(
              draft['client_item_id'] as String,
              'NEEDS_CORRECTION',
              errorDetail: 'The batch was rejected; check which registration needs correction. $message',
            );
          }
          corrections += entries.length;
          continue;
        }
        if (error.statusCode == 409) {
          final message =
              _safeMessage(error.body) ??
              'The operation cannot accept this upload. Your drafts are still saved.';
          for (final draft in entries) {
            await _local.updateDraftStatus(
              draft['client_item_id'] as String,
              'READY_TO_SYNC',
              errorDetail: message,
            );
          }
          blocked += entries.length;
          blockedMessage ??= message;
          continue;
        }
        failed += entries.length;
        for (final draft in entries) {
          await _local.updateDraftStatus(
            draft['client_item_id'] as String,
            'RETRY',
            errorDetail:
                _safeMessage(error.body) ??
                'The upload could not be completed. It will be retried.',
          );
        }
      } catch (error) {
        failed += entries.length;
        for (final draft in entries) {
          await _local.updateDraftStatus(
            draft['client_item_id'] as String,
            'RETRY',
            errorDetail: error.toString(),
          );
        }
      }
    }
    if (failed > 0 || blocked > 0 || corrections > 0) {
      notifyCertificationDraftStatusChanged();
    }
    return CertificationV2QueueResult(
      submitted: submitted,
      failed: failed,
      blocked: blocked,
      corrections: corrections,
      message: blockedMessage,
    );
  }

  String? _safeMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic>
          ? decoded['message']?.toString()
          : null;
    } catch (_) {
      return null;
    }
  }

  /// Re-checks persisted accepted batches without replaying any upload.
  /// Safe to call after reconnecting, resuming the app, or on a timer.
  Future<void> pollProcessingBatches() => _pollExistingBatches();

  Future<void> _pollExistingBatches() async {
    for (final upload in await _local.pendingUploads()) {
      final batchId = upload['batch_id']?.toString();
      if (batchId == null || batchId.isEmpty) continue;
      try {
        debugPrint('🔁 [CertificationV2] Rechecking saved batch $batchId');
        final response = await _poll(batchId, const {});
        await _local.saveUpload(
          clientBatchId: upload['client_batch_id'] as String,
          operationId: upload['operation_id'] as String,
          batchId: batchId,
          status: '${response['status'] ?? 'PROCESSING'}',
          response: response,
        );
        await _applyStandaloneResponse(response);
        if ('${response['status']}' == 'FAILED') {
          await _local.saveUpload(
            clientBatchId: upload['client_batch_id'] as String,
            operationId: upload['operation_id'] as String,
            batchId: batchId,
            status: 'FAILED_HANDLED',
            response: response,
          );
        }
      } catch (error) {
        debugPrint('❌ [CertificationV2] Batch $batchId poll failed: $error');
        // Keep the stored server batch for a later poll; do not replay it.
      }
    }
  }

  Future<Map<String, dynamic>> _submitGroup(
    List<Map<String, dynamic>> drafts,
  ) async {
    final first = drafts.first;
    final clientBatchId = const Uuid().v4();
    final body = {
      'clientBatchId': clientBatchId,
      'operationId': first['operation_id'],
      'items': [
        for (var index = 0; index < drafts.length; index++)
          {
            ...(drafts[index]['payload'] as Map<String, dynamic>),
            'clientItemId': drafts[index]['client_item_id'],
            'sequenceNo': index + 1,
          },
      ],
    };
    for (final draft in drafts) {
      await _local.updateDraftStatus(
        draft['client_item_id'] as String,
        'PENDING',
      );
    }
    final isProducer = first['registration_type'] == 'PRODUCER';
    var response = isProducer
        ? await _upload.submitProducer(body)
        : await _upload.submitWarehouse(body);
    final batchId = response['id']?.toString();
    await _local.saveUpload(
      clientBatchId: clientBatchId,
      operationId: first['operation_id'] as String,
      batchId: batchId,
      status: '${response['status'] ?? 'RECEIVED'}',
      response: response,
    );
    if (batchId != null) response = await _poll(batchId, response);
    await _local.saveUpload(
      clientBatchId: clientBatchId,
      operationId: first['operation_id'] as String,
      batchId: batchId,
      status: '${response['status'] ?? 'PROCESSING'}',
      response: response,
    );
    return response;
  }

  Future<Map<String, dynamic>> _poll(
    String batchId,
    Map<String, dynamic> response,
  ) async {
    for (var attempt = 0; attempt < _initialPollAttempts; attempt++) {
      final status = '${response['status'] ?? ''}';
      debugPrint('⏳ [CertificationV2] Batch $batchId status: $status');
      if (status == 'PROCESSED' || status == 'PARTIAL' || status == 'FAILED') {
        return response;
      }
      await Future<void>.delayed(_initialPollInterval);
      response = await _upload.status(batchId);
    }
    return response;
  }

  Future<int> _applyResponse(
    List<Map<String, dynamic>> drafts,
    Map<String, dynamic> response,
  ) async {
    final batchFailed = '${response['status']}' == 'FAILED';
    final items = (response['items'] as List? ?? const []).whereType<Map>();
    final byClientId = {
      for (final item in items)
        '${item['clientItemId']}': Map<String, dynamic>.from(item),
    };
    for (final draft in drafts) {
      final item = byClientId[draft['client_item_id']];
      final remoteStatus = '${item?['status'] ?? 'PENDING'}';
      final localStatus = batchFailed && remoteStatus == 'PENDING'
          ? 'FAILED'
          : switch (remoteStatus) {
              'APPLIED' => 'APPLIED',
              'REJECTED' => 'REJECTED',
              'NEEDS_REVIEW' => 'NEEDS_REVIEW',
              'CLASSIFIED' => 'CLASSIFIED',
              'FAILED' => 'FAILED',
              _ => 'PENDING',
            };
      await _local.updateDraftStatus(
        draft['client_item_id'] as String,
        localStatus,
        errorDetail:
            item?['errorDetail']?.toString() ??
            (batchFailed
                ? 'The server could not process this upload. It is being handled as a processing issue.'
                : null),
      );
    }
    notifyCertificationDraftStatusChanged();
    return drafts.length;
  }

  Future<void> _applyStandaloneResponse(Map<String, dynamic> response) async {
    final batchFailed = '${response['status']}' == 'FAILED';
    final items = (response['items'] as List? ?? const []).whereType<Map>();
    for (final rawItem in items) {
      final item = Map<String, dynamic>.from(rawItem);
      final clientItemId = item['clientItemId']?.toString();
      if (clientItemId == null || clientItemId.isEmpty) continue;
      final remoteStatus = '${item['status'] ?? 'PENDING'}';
      final status = batchFailed && remoteStatus == 'PENDING'
          ? 'FAILED'
          : switch (remoteStatus) {
              'APPLIED' => 'APPLIED',
              'REJECTED' => 'REJECTED',
              'NEEDS_REVIEW' => 'NEEDS_REVIEW',
              'CLASSIFIED' => 'CLASSIFIED',
              'FAILED' => 'FAILED',
              _ => 'PENDING',
            };
      await _local.updateDraftStatus(
        clientItemId,
        status,
        errorDetail:
            item['errorDetail']?.toString() ??
            (batchFailed
                ? 'The server could not process this upload. It is being handled as a processing issue.'
                : null),
      );
    }
    notifyCertificationDraftStatusChanged();
  }
}

class CertificationV2QueueResult {
  const CertificationV2QueueResult({
    this.submitted = 0,
    this.failed = 0,
    this.blocked = 0,
    this.corrections = 0,
    this.message,
  });
  final int submitted;
  final int failed;
  final int blocked;
  final int corrections;
  final String? message;
}
