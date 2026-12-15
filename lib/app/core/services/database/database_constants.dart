/// Database constants for SQLite offline storage
abstract class DbConstants {
  /// Legacy device-wide database name used before account isolation.
  static const String dbName = 'copramis_offline.db';
  static const String scopedDbPrefix = 'copramis_offline_';
  static const int dbVersion = 17;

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
  static const String stockEventCategories = 'stock_event_categories';
  static const String stockEventTypes = 'stock_event_types';
  static const String stockActivities = 'stock_activities';
  static const String stockOperationMethods = 'stock_operation_methods';
  static const String stockFormConfigs = 'stock_form_configs';
  static const String stockFormFields = 'stock_form_fields';
  static const String stockEventSubmissions = 'stock_event_submissions';
  static const String stockSubmissionActivities = 'stock_submission_activities';
  static const String stockSubmissionForms = 'stock_submission_forms';
  static const String stockBbtGrowers = 'stock_bbt_growers';
  static const String certificationV2Operations = 'certification_v2_operations';
  static const String certificationV2ReferenceData =
      'certification_v2_reference_data';
  static const String certificationV2Drafts = 'certification_v2_drafts';
  static const String certificationV2Uploads = 'certification_v2_uploads';
  static const String certificationV2Corrections =
      'certification_v2_corrections';
}

/// Sync status values for records
abstract class SyncStatus {
  static const String draft = 'DRAFT';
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
