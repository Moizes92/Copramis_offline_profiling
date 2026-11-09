import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Counts only registrations the agent explicitly submitted for online sync.
final certificationV2ReadyDraftCountProvider = FutureProvider<int>((ref) {
  return CertificationV2LocalRepository().readyDraftCount();
});
