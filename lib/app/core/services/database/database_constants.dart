/// Database constants for SQLite offline storage
abstract class DbConstants {
  static const String dbName = 'copramis_offline.db';
  static const int dbVersion = 9;

  // Table names
  static const String syncMetadata = 'sync_metadata';
  static const String locations = 'locations';
  static const String services = 'services';
  static const String requiredFields = 'required_fields';
  static const String requiredDocuments = 'required_documents';
  static const String crops = 'crops';
  static const String growerRegistrations = 'grower_registrations';
  static const String growerFarms = 'grower_farms';
  static const String growerDocuments = 'grower_documents';
  static const String growerDynamicFields = 'grower_dynamic_fields';
  static const String syncQueue = 'sync_queue';
  static const String idMappings = 'id_mappings';
  static const String registrationSessions = 'registration_sessions';
}

/// Sync status values for records
abstract class SyncStatus {
  static const String pending = 'PENDING';
  static const String syncing = 'SYNCING';
  static const String synced = 'SYNCED';
  static const String error = 'ERROR';
}

/// Location hierarchy levels
abstract class LocationLevel {
  static const String country = 'COUNTRY';
  static const String zone = 'ZONE';
  static const String region = 'REGION';
  static const String district = 'DISTRICT';
  static const String council = 'COUNCIL';
  static const String ward = 'WARD';
  static const String village = 'VILLAGE';
}

/// Applicant types for registration
abstract class ApplicantType {
  static const String individual = 'INDIVIDUAL';
  static const String company = 'COMPANY';
}

/// Field types for dynamic forms
abstract class FieldType {
  static const String text = 'TEXT';
  static const String textarea = 'TEXTAREA';
  static const String dropdown = 'DROPDOWN';
  static const String date = 'DATE';
  static const String document = 'DOCUMENT';
  static const String number = 'NUMBER';
  static const String checkbox = 'CHECKBOX';
}
