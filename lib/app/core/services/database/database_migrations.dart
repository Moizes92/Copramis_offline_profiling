import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'database_constants.dart';

/// Database migrations for version control
class DatabaseMigrations {
  static Future<void> onCreate(Database db, int version) async {
    final batch = db.batch();
    _createSyncMetadataTable(batch);
    _createLocationsTable(batch);
    _createServicesTable(batch);
    _createRequiredFieldsTable(batch);
    _createRequiredDocumentsTable(batch);
    _createGrowerRegistrationsTable(batch);
    _createGrowerFarmsTable(batch);
    _createGrowerDocumentsTable(batch);
    _createGrowerDynamicFieldsTable(batch);
    _createSyncQueueTable(batch);
    _createIdMappingsTable(batch);
    _createRegistrationSessionsTable(batch);
    _createCropsTable(batch);
    _createCertificationV2Tables(batch);
    _createCorrectionTable(batch);
    _createStockTraceabilityTables(batch);
    await batch.commit(noResult: true);
  }

  static void _createCorrectionTable(Batch batch) {
    batch.execute(
      '''CREATE TABLE IF NOT EXISTS ${DbConstants.certificationV2Corrections} (
      id TEXT PRIMARY KEY, operation_id TEXT NOT NULL, client_item_id TEXT NOT NULL,
      batch_id TEXT NOT NULL, participant_id TEXT NOT NULL, raw_json TEXT NOT NULL,
      correction_status TEXT NOT NULL, delivered_at TEXT, ack_pending INTEGER NOT NULL DEFAULT 1
    )''',
    );
  }

  static void _createSyncMetadataTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.syncMetadata} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        agent_id TEXT NOT NULL,
        certificate_id TEXT NOT NULL,
        agent_name TEXT,
        status TEXT DEFAULT 'ACTIVE',
        assigned_ward TEXT,
        assigned_service TEXT,
        last_sync_date TEXT,
        last_location_sync TEXT,
        last_document_sync TEXT,
        last_service_sync TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');
  }

  static void _createLocationsTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.locations} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        code TEXT,
        level TEXT NOT NULL,
        parent_id TEXT,
        country_id TEXT,
        zone_id TEXT,
        region_id TEXT,
        district_id TEXT,
        council_id TEXT,
        ward_id TEXT,
        location_path TEXT,
        level_number INTEGER DEFAULT 0
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_locations_level ON ${DbConstants.locations}(level)',
    );
    batch.execute(
      'CREATE INDEX idx_locations_parent ON ${DbConstants.locations}(parent_id)',
    );
    batch.execute(
      'CREATE INDEX idx_locations_ward_level ON ${DbConstants.locations}(ward_id, level)',
    );
  }

  static void _createServicesTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.services} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        description TEXT,
        active INTEGER DEFAULT 1,
        service_code TEXT,
        category TEXT,
        last_modified TEXT
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_services_active ON ${DbConstants.services}(active)',
    );
  }

  static void _createRequiredFieldsTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.requiredFields} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT NOT NULL UNIQUE,
        service_id TEXT NOT NULL,
        name TEXT NOT NULL,
        description TEXT,
        required INTEGER DEFAULT 0,
        field_type TEXT NOT NULL,
        field_options TEXT,
        validation_rules TEXT,
        placeholder TEXT,
        default_value TEXT,
        display_order INTEGER DEFAULT 0,
        FOREIGN KEY (service_id) REFERENCES ${DbConstants.services}(server_id)
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_fields_service ON ${DbConstants.requiredFields}(service_id)',
    );
    batch.execute(
      'CREATE INDEX idx_fields_service_order ON ${DbConstants.requiredFields}(service_id, display_order)',
    );
  }

  static void _createRequiredDocumentsTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.requiredDocuments} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        description TEXT,
        required INTEGER DEFAULT 0,
        validation_rules TEXT,
        document_type TEXT NOT NULL,
        accepted_formats TEXT,
        max_file_size_bytes INTEGER
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_required_docs_type ON ${DbConstants.requiredDocuments}(document_type)',
    );
    batch.execute(
      'CREATE INDEX idx_required_docs_type_name ON ${DbConstants.requiredDocuments}(document_type, name)',
    );
  }

  static void _createGrowerRegistrationsTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.growerRegistrations} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        local_id TEXT UNIQUE,
        server_id TEXT,
        applicant_type TEXT NOT NULL DEFAULT 'INDIVIDUAL',
        first_name TEXT,
        last_name TEXT,
        phone_number TEXT,
        id_number TEXT,
        email TEXT,
        address TEXT,
        business_name TEXT,
        tin_number TEXT,
        village_id TEXT,
        sync_status TEXT DEFAULT 'PENDING',
        session_id TEXT,
        error_message TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (village_id) REFERENCES ${DbConstants.locations}(server_id)
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_reg_status ON ${DbConstants.growerRegistrations}(sync_status)',
    );
    batch.execute(
      'CREATE INDEX idx_reg_created_at ON ${DbConstants.growerRegistrations}(created_at)',
    );
    batch.execute(
      'CREATE INDEX idx_reg_local_id ON ${DbConstants.growerRegistrations}(local_id)',
    );
    batch.execute(
      'CREATE INDEX idx_reg_session ON ${DbConstants.growerRegistrations}(session_id)',
    );
  }

  static void _createGrowerFarmsTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.growerFarms} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        local_id TEXT,
        registration_id INTEGER NOT NULL,
        farm_name TEXT,
        farm_size REAL DEFAULT 0,
        size_unit TEXT DEFAULT 'Acres',
        farm_location TEXT,
        cultivated_area REAL DEFAULT 0,
        land_ownership TEXT,
        current_land_use TEXT,
        soil_type TEXT,
        farming_type TEXT,
        soil_tested INTEGER DEFAULT 0,
        village_id TEXT,
        boundary_points TEXT,
        crops TEXT,
        attachment_path TEXT,
        attachment_type TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (registration_id) REFERENCES ${DbConstants.growerRegistrations}(id) ON DELETE CASCADE
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_farms_reg ON ${DbConstants.growerFarms}(registration_id)',
    );
    batch.execute(
      'CREATE INDEX idx_farms_village ON ${DbConstants.growerFarms}(village_id)',
    );
  }

  static void _createGrowerDocumentsTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.growerDocuments} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        registration_id INTEGER NOT NULL,
        document_type_id TEXT NOT NULL,
        file_name TEXT NOT NULL,
        file_path TEXT NOT NULL,
        mime_type TEXT,
        file_size INTEGER,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (registration_id) REFERENCES ${DbConstants.growerRegistrations}(id) ON DELETE CASCADE,
        FOREIGN KEY (document_type_id) REFERENCES ${DbConstants.requiredDocuments}(server_id)
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_docs_reg ON ${DbConstants.growerDocuments}(registration_id)',
    );
    batch.execute(
      'CREATE INDEX idx_grower_docs_type ON ${DbConstants.growerDocuments}(document_type_id)',
    );
  }

  static void _createGrowerDynamicFieldsTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.growerDynamicFields} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        registration_id INTEGER NOT NULL,
        field_id TEXT NOT NULL,
        field_value TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (registration_id) REFERENCES ${DbConstants.growerRegistrations}(id) ON DELETE CASCADE,
        FOREIGN KEY (field_id) REFERENCES ${DbConstants.requiredFields}(server_id)
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_dynamic_reg ON ${DbConstants.growerDynamicFields}(registration_id)',
    );
    batch.execute(
      'CREATE INDEX idx_dynamic_field ON ${DbConstants.growerDynamicFields}(field_id)',
    );
  }

  static void _createSyncQueueTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.syncQueue} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        registration_id INTEGER NOT NULL,
        status TEXT DEFAULT 'PENDING',
        session_id TEXT,
        retry_count INTEGER DEFAULT 0,
        last_attempt TEXT,
        error_message TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (registration_id) REFERENCES ${DbConstants.growerRegistrations}(id) ON DELETE CASCADE
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_queue_status ON ${DbConstants.syncQueue}(status)',
    );
  }

  static void _createIdMappingsTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.idMappings} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        local_id TEXT NOT NULL UNIQUE,
        server_id TEXT,
        entity_type TEXT NOT NULL,
        entity_local_pk INTEGER NOT NULL,
        sync_status TEXT DEFAULT 'PENDING',
        synced_at TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_mappings_local ON ${DbConstants.idMappings}(local_id)',
    );
    batch.execute(
      'CREATE INDEX idx_mappings_server ON ${DbConstants.idMappings}(server_id)',
    );
    batch.execute(
      'CREATE INDEX idx_mappings_entity ON ${DbConstants.idMappings}(entity_type, entity_local_pk)',
    );
  }

  static void _createRegistrationSessionsTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.registrationSessions} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id TEXT NOT NULL UNIQUE,
        agent_id TEXT,
        certificate_id TEXT,
        status TEXT DEFAULT 'ACTIVE',
        total_registrations INTEGER DEFAULT 0,
        synced_count INTEGER DEFAULT 0,
        started_at TEXT DEFAULT CURRENT_TIMESTAMP,
        completed_at TEXT
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_sessions_agent ON ${DbConstants.registrationSessions}(agent_id)',
    );
    batch.execute(
      'CREATE INDEX idx_sessions_status ON ${DbConstants.registrationSessions}(status)',
    );
  }

  static void _createCropsTable(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.crops} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT NOT NULL UNIQUE,
        hs_code TEXT,
        common_name TEXT NOT NULL
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_crops_name ON ${DbConstants.crops}(common_name)',
    );
  }

  static void _createStockTraceabilityTables(Batch batch) {
    batch.execute('''
      CREATE TABLE ${DbConstants.stockEventCategories} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT NOT NULL UNIQUE,
        category_name TEXT NOT NULL,
        description TEXT,
        display_order INTEGER DEFAULT 0,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    batch.execute('''
      CREATE TABLE ${DbConstants.stockEventTypes} (
        id TEXT PRIMARY KEY,
        event_code TEXT NOT NULL UNIQUE,
        event_name TEXT NOT NULL,
        description TEXT,
        category TEXT NOT NULL,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (category) REFERENCES ${DbConstants.stockEventCategories}(category)
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_stock_events_category ON ${DbConstants.stockEventTypes}(category)',
    );

    batch.execute('''
      CREATE TABLE ${DbConstants.stockActivities} (
        id TEXT PRIMARY KEY,
        event_type_id TEXT NOT NULL,
        activity_name TEXT NOT NULL,
        description TEXT,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (event_type_id) REFERENCES ${DbConstants.stockEventTypes}(id) ON DELETE CASCADE
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_stock_activities_event ON ${DbConstants.stockActivities}(event_type_id)',
    );

    batch.execute('''
      CREATE TABLE ${DbConstants.stockOperationMethods} (
        id TEXT PRIMARY KEY,
        activity_id TEXT NOT NULL,
        method_name TEXT NOT NULL,
        description TEXT,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (activity_id) REFERENCES ${DbConstants.stockActivities}(id) ON DELETE CASCADE
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_stock_methods_activity ON ${DbConstants.stockOperationMethods}(activity_id)',
    );

    batch.execute('''
      CREATE TABLE ${DbConstants.stockFormConfigs} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        event_type_id TEXT NOT NULL,
        form_no INTEGER NOT NULL,
        name TEXT NOT NULL,
        crop_id TEXT,
        raw_json TEXT NOT NULL,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP,
        UNIQUE(event_type_id, form_no),
        FOREIGN KEY (event_type_id) REFERENCES ${DbConstants.stockEventTypes}(id) ON DELETE CASCADE
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_stock_forms_event ON ${DbConstants.stockFormConfigs}(event_type_id)',
    );

    batch.execute('''
      CREATE TABLE ${DbConstants.stockFormFields} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        event_type_id TEXT NOT NULL,
        form_no INTEGER NOT NULL,
        name TEXT NOT NULL,
        label TEXT NOT NULL,
        field_type TEXT NOT NULL,
        required INTEGER DEFAULT 0,
        options_json TEXT,
        validation_json TEXT,
        display_order INTEGER DEFAULT 0,
        UNIQUE(event_type_id, form_no, name),
        FOREIGN KEY (event_type_id) REFERENCES ${DbConstants.stockEventTypes}(id) ON DELETE CASCADE
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_stock_fields_form ON ${DbConstants.stockFormFields}(event_type_id, form_no)',
    );

    batch.execute('''
      CREATE TABLE ${DbConstants.stockEventSubmissions} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        submission_id TEXT NOT NULL UNIQUE,
        event_type_id TEXT NOT NULL,
        event_code TEXT NOT NULL,
        traceability_master_id TEXT,
        trace_code TEXT,
        event_date TEXT NOT NULL,
        notes TEXT,
        grower_id TEXT,
        farm_id TEXT,
        crop_id TEXT,
        latitude REAL,
        longitude REAL,
        geo_location TEXT,
        photo_url TEXT,
        photo_path TEXT,
        sync_status TEXT DEFAULT 'PENDING',
        server_crop_event_id TEXT,
        error_message TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (event_type_id) REFERENCES ${DbConstants.stockEventTypes}(id)
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_stock_submissions_status ON ${DbConstants.stockEventSubmissions}(sync_status)',
    );
    batch.execute(
      'CREATE INDEX idx_stock_submissions_event ON ${DbConstants.stockEventSubmissions}(event_type_id, created_at)',
    );

    batch.execute('''
      CREATE TABLE ${DbConstants.stockSubmissionActivities} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        submission_local_id INTEGER NOT NULL,
        activity_ids_json TEXT NOT NULL,
        operation_method_ids_json TEXT NOT NULL,
        activity_date TEXT,
        labourers_count INTEGER,
        professional_id TEXT,
        professional_name TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (submission_local_id) REFERENCES ${DbConstants.stockEventSubmissions}(id) ON DELETE CASCADE
      )
    ''');

    batch.execute('''
      CREATE TABLE ${DbConstants.stockSubmissionForms} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        submission_local_id INTEGER NOT NULL,
        form_no INTEGER NOT NULL,
        form_data_json TEXT NOT NULL,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        UNIQUE(submission_local_id, form_no),
        FOREIGN KEY (submission_local_id) REFERENCES ${DbConstants.stockEventSubmissions}(id) ON DELETE CASCADE
      )
    ''');
    _createStockBbtGrowersTable(batch);
  }

  static void _createStockBbtGrowersTable(Batch batch) {
    batch.execute('''
      CREATE TABLE IF NOT EXISTS ${DbConstants.stockBbtGrowers} (
        id TEXT PRIMARY KEY,
        grower_name TEXT,
        email TEXT,
        phone TEXT,
        certificate_id TEXT,
        certificate_status TEXT,
        farms_json TEXT NOT NULL,
        raw_json TEXT NOT NULL,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_stock_bbt_growers_name ON ${DbConstants.stockBbtGrowers}(grower_name)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_stock_bbt_growers_certificate ON ${DbConstants.stockBbtGrowers}(certificate_id)',
    );
  }

  static Future<void> onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 17 && newVersion >= 17) {
      final batch = db.batch();
      _createCorrectionTable(batch);
      await batch.commit(noResult: true);
    }
    if (oldVersion < 2) {
      await _migrateV1ToV2(db);
    }
    if (oldVersion < 3) {
      await _migrateV2ToV3(db);
    }
    if (oldVersion < 4) {
      await _migrateV3ToV4(db);
    }
    if (oldVersion < 5) {
      await _migrateV4ToV5(db);
    }
    if (oldVersion < 6) {
      await _migrateV5ToV6(db);
    }
    if (oldVersion < 7) {
      await _migrateV6ToV7(db);
    }
    if (oldVersion < 8) {
      await _migrateV7ToV8(db);
    }
    if (oldVersion < 9) {
      await _migrateV8ToV9(db);
    }
    if (oldVersion < 10) {
      await _migrateV9ToV10(db);
    }
    if (oldVersion < 11) {
      await _migrateV10ToV11(db);
    }
    if (oldVersion < 12) {
      await _migrateV11ToV12(db);
    }
    if (oldVersion < 13) {
      await _migrateV12ToV13(db);
    }
    if (oldVersion == 13) {
      await _migrateV13ToV14(db);
    }
    if (oldVersion < 15) {
      final columns = await db.rawQuery(
        'PRAGMA table_info(${DbConstants.certificationV2Drafts})',
      );
      if (!columns.any((column) => column['name'] == 'client_batch_id')) {
        await db.execute(
          'ALTER TABLE ${DbConstants.certificationV2Drafts} '
          'ADD COLUMN client_batch_id TEXT',
        );
      }
    }
  }

  /// Creates a separate certification-v2 store. It intentionally leaves all
  /// legacy and traceability tables intact until a data-ownership audit
  /// authorizes their removal.
  static Future<void> _migrateV12ToV13(Database db) async {
    final batch = db.batch();
    _createCertificationV2Tables(batch);
    await batch.commit(noResult: true);
  }

  /// v2 operations are scoped by wards, never districts.
  static Future<void> _migrateV13ToV14(Database db) async {
    await db.execute('''ALTER TABLE ${DbConstants.certificationV2Operations}
      RENAME COLUMN district_ids_json TO ward_ids_json''');
  }

  static void _createCertificationV2Tables(Batch batch) {
    batch.execute(
      '''CREATE TABLE IF NOT EXISTS ${DbConstants.certificationV2Operations} (
      id TEXT PRIMARY KEY, code TEXT NOT NULL, name TEXT NOT NULL,
      registration_type TEXT NOT NULL, operation_type TEXT NOT NULL,
      ward_ids_json TEXT NOT NULL, raw_json TEXT NOT NULL,
      updated_at TEXT DEFAULT CURRENT_TIMESTAMP)''',
    );
    batch.execute(
      '''CREATE TABLE IF NOT EXISTS ${DbConstants.certificationV2ReferenceData} (
      id INTEGER PRIMARY KEY AUTOINCREMENT, operation_id TEXT NOT NULL,
      kind TEXT NOT NULL, payload_json TEXT NOT NULL, UNIQUE(operation_id, kind))''',
    );
    batch.execute(
      '''CREATE TABLE IF NOT EXISTS ${DbConstants.certificationV2Drafts} (
      id INTEGER PRIMARY KEY AUTOINCREMENT, client_item_id TEXT NOT NULL UNIQUE,
      operation_id TEXT NOT NULL, registration_type TEXT NOT NULL,
      payload_json TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'DRAFT',
      client_batch_id TEXT,
      error_detail TEXT, created_at TEXT DEFAULT CURRENT_TIMESTAMP,
      updated_at TEXT DEFAULT CURRENT_TIMESTAMP)''',
    );
    batch.execute(
      '''CREATE TABLE IF NOT EXISTS ${DbConstants.certificationV2Uploads} (
      id INTEGER PRIMARY KEY AUTOINCREMENT, client_batch_id TEXT NOT NULL UNIQUE,
      operation_id TEXT NOT NULL, batch_id TEXT, status TEXT NOT NULL,
      response_json TEXT, updated_at TEXT DEFAULT CURRENT_TIMESTAMP)''',
    );
  }

  /// Migration from version 11 to version 12
  /// Adds human-readable geo location to stock event submissions.
  static Future<void> _migrateV11ToV12(Database db) async {
    try {
      await db.execute(
        'ALTER TABLE ${DbConstants.stockEventSubmissions} ADD COLUMN geo_location TEXT',
      );
      debugPrint(
        '[Migration v11->v12] Added geo_location to stock submissions',
      );
    } catch (e) {
      debugPrint('[Migration v11->v12] geo_location column already exists: $e');
    }
  }

  /// Migration from version 10 to version 11
  /// Adds local BBT grower/farm cache for stock traceability.
  static Future<void> _migrateV10ToV11(Database db) async {
    try {
      final batch = db.batch();
      _createStockBbtGrowersTable(batch);
      await batch.commit(noResult: true);
      debugPrint('[Migration v10->v11] Created stock BBT growers table');
    } catch (e) {
      debugPrint('[Migration v10->v11] Error creating BBT growers table: $e');
    }
  }

  /// Migration from version 9 to version 10
  /// Adds stock traceability offline config and submission tables.
  static Future<void> _migrateV9ToV10(Database db) async {
    try {
      final batch = db.batch();
      _createStockTraceabilityTables(batch);
      await batch.commit(noResult: true);
      debugPrint('[Migration v9→v10] Created stock traceability tables');
    } catch (e) {
      debugPrint('[Migration v9→v10] Error creating stock tables: $e');
    }
  }

  /// Migration from version 8 to version 9
  /// Adds indexes used by dashboard listing and common form lookups.
  static Future<void> _migrateV8ToV9(Database db) async {
    try {
      final batch = db.batch();
      batch.execute(
        'CREATE INDEX IF NOT EXISTS idx_reg_created_at ON '
        '${DbConstants.growerRegistrations}(created_at)',
      );
      batch.execute(
        'CREATE INDEX IF NOT EXISTS idx_locations_ward_level ON '
        '${DbConstants.locations}(ward_id, level)',
      );
      batch.execute(
        'CREATE INDEX IF NOT EXISTS idx_services_active ON '
        '${DbConstants.services}(active)',
      );
      batch.execute(
        'CREATE INDEX IF NOT EXISTS idx_fields_service_order ON '
        '${DbConstants.requiredFields}(service_id, display_order)',
      );
      batch.execute(
        'CREATE INDEX IF NOT EXISTS idx_required_docs_type_name ON '
        '${DbConstants.requiredDocuments}(document_type, name)',
      );
      await batch.commit(noResult: true);
      debugPrint('[Migration v8→v9] Added dashboard and form lookup indexes');
    } catch (e) {
      debugPrint('[Migration v8→v9] Error adding lookup indexes: $e');
    }
  }

  /// Migration from version 7 to version 8
  /// Adds attachment_type column to grower_farms
  static Future<void> _migrateV7ToV8(Database db) async {
    try {
      await db.execute(
        'ALTER TABLE ${DbConstants.growerFarms} ADD COLUMN attachment_type TEXT',
      );
      debugPrint(
        '[Migration v7→v8] Added attachment_type column to grower_farms',
      );
    } catch (e) {
      debugPrint(
        '[Migration v7→v8] attachment_type column already exists: \$e',
      );
    }
  }

  /// Migration from version 6 to version 7
  /// Adds crops lookup table for synced crop data
  static Future<void> _migrateV6ToV7(Database db) async {
    try {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS ${DbConstants.crops} (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          server_id TEXT NOT NULL UNIQUE,
          hs_code TEXT,
          common_name TEXT NOT NULL
        )
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_crops_name ON ${DbConstants.crops}(common_name)',
      );
      debugPrint('[Migration v6→v7] Created crops table');
    } catch (e) {
      debugPrint('[Migration v6→v7] Error creating crops table: \$e');
    }
  }

  /// Migration from version 5 to version 6
  /// Adds tin_number column to grower_registrations
  static Future<void> _migrateV5ToV6(Database db) async {
    try {
      await db.execute(
        'ALTER TABLE ${DbConstants.growerRegistrations} ADD COLUMN tin_number TEXT',
      );
      debugPrint(
        '[Migration v5→v6] Added tin_number column to grower_registrations',
      );
    } catch (e) {
      debugPrint('[Migration v5→v6] tin_number column already exists: \$e');
    }
  }

  /// Migration from version 4 to version 5
  /// Adds business_name column to grower_registrations
  static Future<void> _migrateV4ToV5(Database db) async {
    try {
      await db.execute(
        'ALTER TABLE ${DbConstants.growerRegistrations} ADD COLUMN business_name TEXT',
      );
      debugPrint(
        '[Migration v4→v5] Added business_name column to grower_registrations',
      );
    } catch (e) {
      debugPrint('[Migration v4→v5] business_name column already exists: \$e');
    }
  }

  /// Migration from version 3 to version 4
  /// Adds local_id column to grower_farms for offline UUID tracking
  static Future<void> _migrateV3ToV4(Database db) async {
    try {
      await db.execute(
        'ALTER TABLE ${DbConstants.growerFarms} ADD COLUMN local_id TEXT',
      );
      debugPrint('[Migration v3→v4] Added local_id column to grower_farms');
    } catch (e) {
      debugPrint('[Migration v3→v4] local_id column already exists: $e');
    }
  }

  /// Migration from version 2 to version 3
  /// Adds farm_location column to grower_farms (safe – ignores duplicate column)
  static Future<void> _migrateV2ToV3(Database db) async {
    try {
      await db.execute(
        'ALTER TABLE ${DbConstants.growerFarms} ADD COLUMN farm_location TEXT',
      );
    } catch (e) {
      // Column already exists (e.g. device was on a schema that included
      // farm_location in the original CREATE TABLE). Safe to ignore.
      debugPrint('[Migration v2→v3] farm_location column already exists: $e');
    }
  }

  /// Migration from version 1 to version 2
  /// Adds UUID support, ID mappings, and session tracking
  static Future<void> _migrateV1ToV2(Database db) async {
    final batch = db.batch();

    // Add local_id column to grower_registrations
    batch.execute(
      'ALTER TABLE ${DbConstants.growerRegistrations} ADD COLUMN local_id TEXT',
    );

    // Add indexes to grower_registrations
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_reg_local_id ON ${DbConstants.growerRegistrations}(local_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_reg_session ON ${DbConstants.growerRegistrations}(session_id)',
    );

    // Add indexes to existing tables
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_farms_village ON ${DbConstants.growerFarms}(village_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_docs_reg ON ${DbConstants.growerDocuments}(registration_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_grower_docs_type ON ${DbConstants.growerDocuments}(document_type_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_dynamic_reg ON ${DbConstants.growerDynamicFields}(registration_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_dynamic_field ON ${DbConstants.growerDynamicFields}(field_id)',
    );

    // Create new tables
    _createIdMappingsTable(batch);
    _createRegistrationSessionsTable(batch);

    await batch.commit(noResult: true);
  }
}
