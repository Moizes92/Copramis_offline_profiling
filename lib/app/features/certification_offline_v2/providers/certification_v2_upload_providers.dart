import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Counts registrations ready to upload and records accepted by the backend
/// but still being processed there.
final certificationV2ReadyDraftCountProvider = FutureProvider<int>((ref) {
  return CertificationV2LocalRepository().activeSyncCount();
});
