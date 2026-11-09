import 'offline_operation.dart';

enum ProfileChoice { newProfile, existingProfile, knownOffline }
enum AccountChoice { noAccount, existingAccount, createAccount }

class CertificationRegistrationSetup {
  const CertificationRegistrationSetup({
    required this.operation,
    required this.profileChoice,
    required this.accountChoice,
    required this.identityNumber,
  });

  final OfflineOperation operation;
  final ProfileChoice profileChoice;
  final AccountChoice accountChoice;
  final String identityNumber;
}
