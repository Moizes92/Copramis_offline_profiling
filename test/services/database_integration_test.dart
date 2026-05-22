// ignore_for_file: avoid_print


import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite/sqflite.dart';
import 'package:copramis_tool/app/core/services/database/database_constants.dart';
import 'package:copramis_tool/app/core/services/database/database_migrations.dart';
import 'package:copramis_tool/app/core/services/id_generation_service.dart';
import 'package:copramis_tool/app/core/models/local/id_mapping_model.dart';
import 'package:copramis_tool/app/core/models/local/registration_session_model.dart';

/// Integration tests for database operations with real SQLite.
///
/// These tests verify:
/// - Database schema creation
/// - Grower registration CRUD operations
/// - UUID generation and ID mapping
/// - Session tracking
/// - Foreign key constraints
/// - Transaction integrity
void main() {
  // Initialize sqflite_ffi for desktop testing
  late Database db;

  setUpAll(() {
    // Initialize FFI for testing
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    // Create fresh in-memory database for each test
    db = await openDatabase(
      inMemoryDatabasePath,
      version: DbConstants.dbVersion,
      onCreate: DatabaseMigrations.onCreate,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  });

  tearDown(() async {
    await db.close();
  });

  // Helper function to create a location record (required for foreign key)
  Future<String> createTestLocation(
    Database db,
    String serverId, {
    String name = 'Test Village',
  }) async {
    await db.insert(DbConstants.locations, {
      'server_id': serverId,
      'name': name,
      'level': 'VILLAGE',
      'level_number': 7,
    });
    return serverId;
  }

  group('Database Schema Tests', () {
    test('creates all required tables', () async {
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
      );

      final tableNames = tables.map((t) => t['name'] as String).toList();
      print('Created tables: $tableNames');

      expect(tableNames, contains(DbConstants.growerRegistrations));
      expect(tableNames, contains(DbConstants.growerFarms));
      expect(tableNames, contains(DbConstants.growerDocuments));
      expect(tableNames, contains(DbConstants.growerDynamicFields));
      expect(tableNames, contains(DbConstants.syncQueue));
      expect(tableNames, contains(DbConstants.idMappings));
      expect(tableNames, contains(DbConstants.registrationSessions));
      expect(tableNames, contains(DbConstants.locations));
      expect(tableNames, contains(DbConstants.services));
    });

    test('grower_registrations table has local_id column', () async {
      final columns = await db.rawQuery(
        "PRAGMA table_info(${DbConstants.growerRegistrations})",
      );

      final columnNames = columns.map((c) => c['name'] as String).toList();
      print('grower_registrations columns: $columnNames');

      expect(columnNames, contains('local_id'));
      expect(columnNames, contains('server_id'));
      expect(columnNames, contains('sync_status'));
      expect(columnNames, contains('session_id'));
    });

    test('id_mappings table has correct schema', () async {
      final columns = await db.rawQuery(
        "PRAGMA table_info(${DbConstants.idMappings})",
      );

      final columnNames = columns.map((c) => c['name'] as String).toList();
      print('id_mappings columns: $columnNames');

      expect(columnNames, contains('local_id'));
      expect(columnNames, contains('server_id'));
      expect(columnNames, contains('entity_type'));
      expect(columnNames, contains('entity_local_pk'));
      expect(columnNames, contains('sync_status'));
    });

    test('registration_sessions table has correct schema', () async {
      final columns = await db.rawQuery(
        "PRAGMA table_info(${DbConstants.registrationSessions})",
      );

      final columnNames = columns.map((c) => c['name'] as String).toList();
      print('registration_sessions columns: $columnNames');

      expect(columnNames, contains('session_id'));
      expect(columnNames, contains('agent_id'));
      expect(columnNames, contains('status'));
      expect(columnNames, contains('total_registrations'));
      expect(columnNames, contains('synced_count'));
    });
  });

  group('Grower Registration CRUD Tests', () {
    test('saves grower registration with UUID', () async {
      final localId = IdGenerationService.generateLocalId();
      final now = DateTime.now().toIso8601String();

      // Create location first (required by foreign key)
      await createTestLocation(db, 'village-123', name: 'Mwanza Village');

      final regId = await db.insert(DbConstants.growerRegistrations, {
        'local_id': localId,
        'first_name': 'John',
        'last_name': 'Mwanza',
        'phone_number': '+255712345678',
        'village_id': 'village-123',
        'sync_status': SyncStatus.pending,
        'created_at': now,
        'updated_at': now,
      });

      expect(regId, greaterThan(0));
      print('Created registration with ID: $regId, local_id: $localId');

      // Verify the data was saved correctly
      final saved = await db.query(
        DbConstants.growerRegistrations,
        where: 'id = ?',
        whereArgs: [regId],
      );

      expect(saved.length, equals(1));
      expect(saved.first['local_id'], equals(localId));
      expect(saved.first['first_name'], equals('John'));
      expect(saved.first['last_name'], equals('Mwanza'));
      expect(saved.first['sync_status'], equals(SyncStatus.pending));
    });

    test('saves registration with related farm data', () async {
      final localId = IdGenerationService.generateLocalId();
      final now = DateTime.now().toIso8601String();

      // Create location first (required by foreign key)
      await createTestLocation(db, 'village-456', name: 'Kitundu Village');

      // Insert registration
      final regId = await db.insert(DbConstants.growerRegistrations, {
        'local_id': localId,
        'first_name': 'Maria',
        'last_name': 'Kitundu',
        'phone_number': '+255755555555',
        'village_id': 'village-456',
        'sync_status': SyncStatus.pending,
        'created_at': now,
        'updated_at': now,
      });

      // Insert farm
      final farmId = await db.insert(DbConstants.growerFarms, {
        'registration_id': regId,
        'farm_name': 'Coconut Paradise',
        'farm_size': 2.5,
        'size_unit': 'Hectares',
        'boundary_points': '[{"lat": -6.7924, "lng": 39.2083}]',
        'crops': '["COCONUT"]',
        'created_at': now,
      });

      expect(farmId, greaterThan(0));
      print('Created farm with ID: $farmId for registration: $regId');

      // Verify farm is linked to registration
      final farms = await db.query(
        DbConstants.growerFarms,
        where: 'registration_id = ?',
        whereArgs: [regId],
      );

      expect(farms.length, equals(1));
      expect(farms.first['farm_name'], equals('Coconut Paradise'));
      expect(farms.first['farm_size'], equals(2.5));
    });

    test('saves multiple farms per registration', () async {
      final localId = IdGenerationService.generateLocalId();
      final now = DateTime.now().toIso8601String();

      // Create location first (required by foreign key)
      await createTestLocation(db, 'village-789', name: 'Makame Village');

      final regId = await db.insert(DbConstants.growerRegistrations, {
        'local_id': localId,
        'first_name': 'Hassan',
        'last_name': 'Makame',
        'phone_number': '+255777777777',
        'village_id': 'village-789',
        'sync_status': SyncStatus.pending,
        'created_at': now,
        'updated_at': now,
      });

      // Insert multiple farms
      for (int i = 1; i <= 3; i++) {
        await db.insert(DbConstants.growerFarms, {
          'registration_id': regId,
          'farm_name': 'Farm $i',
          'farm_size': i * 1.5,
          'size_unit': 'Hectares',
          'created_at': now,
        });
      }

      final farms = await db.query(
        DbConstants.growerFarms,
        where: 'registration_id = ?',
        whereArgs: [regId],
      );

      expect(farms.length, equals(3));
      print('Created ${farms.length} farms for registration: $regId');
    });

    test('saves dynamic field values', () async {
      final localId = IdGenerationService.generateLocalId();
      final now = DateTime.now().toIso8601String();

      // Create location first (required by foreign key)
      await createTestLocation(db, 'village-000', name: 'Said Village');

      final regId = await db.insert(DbConstants.growerRegistrations, {
        'local_id': localId,
        'first_name': 'Fatma',
        'last_name': 'Said',
        'phone_number': '+255766666666',
        'village_id': 'village-000',
        'sync_status': SyncStatus.pending,
        'created_at': now,
        'updated_at': now,
      });

      // First insert service (for foreign key chain)
      await db.insert(DbConstants.services, {
        'server_id': 'service-test',
        'name': 'Test Service',
      });

      // First insert required fields (for foreign key)
      await db.insert(DbConstants.requiredFields, {
        'server_id': 'field-land-ownership',
        'service_id': 'service-test',
        'name': 'Land Ownership',
        'field_type': 'SELECT',
      });
      await db.insert(DbConstants.requiredFields, {
        'server_id': 'field-years-farming',
        'service_id': 'service-test',
        'name': 'Years Farming',
        'field_type': 'NUMBER',
      });

      // Insert dynamic field responses
      await db.insert(DbConstants.growerDynamicFields, {
        'registration_id': regId,
        'field_id': 'field-land-ownership',
        'field_value': 'OWNED',
        'created_at': now,
      });

      await db.insert(DbConstants.growerDynamicFields, {
        'registration_id': regId,
        'field_id': 'field-years-farming',
        'field_value': '15',
        'created_at': now,
      });

      final fields = await db.query(
        DbConstants.growerDynamicFields,
        where: 'registration_id = ?',
        whereArgs: [regId],
      );

      expect(fields.length, equals(2));
      print('Saved ${fields.length} dynamic fields for registration: $regId');
    });
  });

  group('ID Mapping Tests', () {
    test('creates ID mapping for new registration', () async {
      final localId = IdGenerationService.generateLocalId();
      final now = DateTime.now().toIso8601String();

      // Create location first (required by foreign key)
      await createTestLocation(db, 'village-test', name: 'Test Village');

      // Insert registration
      final regId = await db.insert(DbConstants.growerRegistrations, {
        'local_id': localId,
        'first_name': 'Test',
        'last_name': 'User',
        'phone_number': '+255700000001',
        'village_id': 'village-test',
        'sync_status': SyncStatus.pending,
        'created_at': now,
        'updated_at': now,
      });

      // Create ID mapping
      final mapping = IdMappingModel.forInsert(
        localId: localId,
        entityType: EntityType.registration,
        entityLocalPk: regId,
      );

      final mappingId = await db.insert(
        DbConstants.idMappings,
        IdMappingModel.toDbMap(mapping),
      );

      expect(mappingId, greaterThan(0));
      print('Created ID mapping: $mappingId for local_id: $localId');

      // Verify mapping
      final saved = await db.query(
        DbConstants.idMappings,
        where: 'local_id = ?',
        whereArgs: [localId],
      );

      expect(saved.length, equals(1));
      expect(saved.first['entity_type'], equals(EntityType.registration));
      expect(saved.first['entity_local_pk'], equals(regId));
      expect(saved.first['sync_status'], equals(MappingSyncStatus.pending));
    });

    test('updates ID mapping with server ID after sync', () async {
      final localId = IdGenerationService.generateLocalId();
      final serverId = 'server-uuid-12345';
      final now = DateTime.now().toIso8601String();

      // Create location first (required by foreign key)
      await createTestLocation(db, 'village-sync', name: 'Sync Village');

      // Insert registration
      final regId = await db.insert(DbConstants.growerRegistrations, {
        'local_id': localId,
        'first_name': 'Sync',
        'last_name': 'Test',
        'phone_number': '+255700000002',
        'village_id': 'village-sync',
        'sync_status': SyncStatus.pending,
        'created_at': now,
        'updated_at': now,
      });

      // Create initial mapping
      final mapping = IdMappingModel.forInsert(
        localId: localId,
        entityType: EntityType.registration,
        entityLocalPk: regId,
      );

      await db.insert(DbConstants.idMappings, IdMappingModel.toDbMap(mapping));

      // Update mapping after "sync"
      await db.update(
        DbConstants.idMappings,
        {
          'server_id': serverId,
          'sync_status': MappingSyncStatus.mapped,
          'synced_at': now,
        },
        where: 'local_id = ?',
        whereArgs: [localId],
      );

      // Also update registration
      await db.update(
        DbConstants.growerRegistrations,
        {
          'server_id': serverId,
          'sync_status': SyncStatus.synced,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [regId],
      );

      // Verify updates
      final mapping2 = await db.query(
        DbConstants.idMappings,
        where: 'local_id = ?',
        whereArgs: [localId],
      );

      expect(mapping2.first['server_id'], equals(serverId));
      expect(mapping2.first['sync_status'], equals(MappingSyncStatus.mapped));

      final reg = await db.query(
        DbConstants.growerRegistrations,
        where: 'id = ?',
        whereArgs: [regId],
      );

      expect(reg.first['sync_status'], equals(SyncStatus.synced));
      expect(reg.first['server_id'], equals(serverId));

      print(
        'Successfully simulated sync: local_id=$localId -> server_id=$serverId',
      );
    });
  });

  group('Registration Session Tests', () {
    test('creates new registration session', () async {
      final sessionId = IdGenerationService.generateSessionId();
      final session = RegistrationSessionModel.createNew(
        sessionId: sessionId,
        agentId: 'agent-001',
        certificateId: 'cert-001',
      );

      final id = await db.insert(
        DbConstants.registrationSessions,
        RegistrationSessionModel.toDbMap(session),
      );

      expect(id, greaterThan(0));
      print('Created session: $sessionId');

      final saved = await db.query(
        DbConstants.registrationSessions,
        where: 'session_id = ?',
        whereArgs: [sessionId],
      );

      expect(saved.length, equals(1));
      expect(saved.first['status'], equals(SessionStatus.active));
      expect(saved.first['agent_id'], equals('agent-001'));
      expect(saved.first['total_registrations'], equals(0));
    });

    test('increments registration count in session', () async {
      final sessionId = IdGenerationService.generateSessionId();
      final now = DateTime.now().toIso8601String();

      // Create location first (required by foreign key)
      await createTestLocation(db, 'village-batch', name: 'Batch Village');

      // Create session with initial count
      await db.insert(DbConstants.registrationSessions, {
        'session_id': sessionId,
        'agent_id': 'agent-batch',
        'status': SessionStatus.active,
        'total_registrations': 0,
        'synced_count': 0,
        'started_at': now,
      });

      // Simulate adding 5 registrations
      for (int i = 0; i < 5; i++) {
        final localId = IdGenerationService.generateLocalId();
        await db.insert(DbConstants.growerRegistrations, {
          'local_id': localId,
          'first_name': 'Grower',
          'last_name': '$i',
          'phone_number': '+25571234567$i',
          'village_id': 'village-batch',
          'sync_status': SyncStatus.pending,
          'session_id': sessionId,
          'created_at': now,
          'updated_at': now,
        });

        // Update session count
        await db.rawUpdate(
          '''
          UPDATE ${DbConstants.registrationSessions}
          SET total_registrations = total_registrations + 1
          WHERE session_id = ?
        ''',
          [sessionId],
        );
      }

      // Verify session count
      final session = await db.query(
        DbConstants.registrationSessions,
        where: 'session_id = ?',
        whereArgs: [sessionId],
      );

      expect(session.first['total_registrations'], equals(5));
      print(
        'Session $sessionId has ${session.first['total_registrations']} registrations',
      );
    });
  });

  group('Sync Queue Tests', () {
    test('adds registration to sync queue', () async {
      final localId = IdGenerationService.generateLocalId();
      final sessionId = IdGenerationService.generateSessionId();
      final now = DateTime.now().toIso8601String();

      // Create location first (required by foreign key)
      await createTestLocation(db, 'village-queue', name: 'Queue Village');

      final regId = await db.insert(DbConstants.growerRegistrations, {
        'local_id': localId,
        'first_name': 'Queue',
        'last_name': 'Test',
        'phone_number': '+255700000003',
        'village_id': 'village-queue',
        'sync_status': SyncStatus.pending,
        'session_id': sessionId,
        'created_at': now,
        'updated_at': now,
      });

      final queueId = await db.insert(DbConstants.syncQueue, {
        'registration_id': regId,
        'status': SyncStatus.pending,
        'session_id': sessionId,
        'created_at': now,
      });

      expect(queueId, greaterThan(0));

      final queue = await db.query(
        DbConstants.syncQueue,
        where: 'status = ?',
        whereArgs: [SyncStatus.pending],
      );

      expect(queue.length, greaterThanOrEqualTo(1));
      print('Sync queue has ${queue.length} pending items');
    });

    test('retrieves pending registrations in FIFO order', () async {
      final now = DateTime.now();

      // Create location first (required by foreign key)
      await createTestLocation(db, 'village-fifo', name: 'FIFO Village');

      // Create 3 registrations with different timestamps
      for (int i = 0; i < 3; i++) {
        final timestamp = now.add(Duration(seconds: i)).toIso8601String();
        final localId = IdGenerationService.generateLocalId();

        await db.insert(DbConstants.growerRegistrations, {
          'local_id': localId,
          'first_name': 'FIFO',
          'last_name': 'Test$i',
          'phone_number': '+25570000100$i',
          'village_id': 'village-fifo',
          'sync_status': SyncStatus.pending,
          'created_at': timestamp,
          'updated_at': timestamp,
        });
      }

      // Query pending registrations in order
      final pending = await db.query(
        DbConstants.growerRegistrations,
        where: 'sync_status = ?',
        whereArgs: [SyncStatus.pending],
        orderBy: 'created_at ASC',
      );

      expect(pending.length, greaterThanOrEqualTo(3));

      // Verify FIFO order
      expect(pending[0]['last_name'], equals('Test0'));
      expect(pending[1]['last_name'], equals('Test1'));
      expect(pending[2]['last_name'], equals('Test2'));

      print(
        'FIFO order verified: ${pending.map((p) => p['last_name']).toList()}',
      );
    });
  });

  group('Transaction Integrity Tests', () {
    test('rolls back transaction on error', () async {
      final localId = IdGenerationService.generateLocalId();
      final now = DateTime.now().toIso8601String();

      // Create location first (required by foreign key)
      await createTestLocation(db, 'village-txn', name: 'Transaction Village');

      try {
        await db.transaction((txn) async {
          // Insert registration
          await txn.insert(DbConstants.growerRegistrations, {
            'local_id': localId,
            'first_name': 'Transaction',
            'last_name': 'Test',
            'phone_number': '+255700000004',
            'village_id': 'village-txn',
            'sync_status': SyncStatus.pending,
            'created_at': now,
            'updated_at': now,
          });

          // Force an error - insert into non-existent table
          await txn.insert('nonexistent_table', {'foo': 'bar'});
        });
      } catch (e) {
        print('Transaction failed as expected: $e');
      }

      // Verify registration was NOT saved (rolled back)
      final saved = await db.query(
        DbConstants.growerRegistrations,
        where: 'local_id = ?',
        whereArgs: [localId],
      );

      expect(saved.length, equals(0));
      print('Transaction rollback verified - no orphan data');
    });

    test('commits complete transaction successfully', () async {
      final localId = IdGenerationService.generateLocalId();
      final now = DateTime.now().toIso8601String();

      // Create location first (required by foreign key)
      await createTestLocation(
        db,
        'village-complete',
        name: 'Complete Village',
      );

      await db.transaction((txn) async {
        // Insert registration
        final regId = await txn.insert(DbConstants.growerRegistrations, {
          'local_id': localId,
          'first_name': 'Complete',
          'last_name': 'Transaction',
          'phone_number': '+255700000005',
          'village_id': 'village-complete',
          'sync_status': SyncStatus.pending,
          'created_at': now,
          'updated_at': now,
        });

        // Insert farm
        await txn.insert(DbConstants.growerFarms, {
          'registration_id': regId,
          'farm_name': 'Transaction Farm',
          'farm_size': 3.0,
          'size_unit': 'Hectares',
          'created_at': now,
        });

        // Insert ID mapping
        await txn.insert(DbConstants.idMappings, {
          'local_id': localId,
          'entity_type': EntityType.registration,
          'entity_local_pk': regId,
          'sync_status': MappingSyncStatus.pending,
          'created_at': now,
        });
      });

      // Verify all data was committed
      final regs = await db.query(
        DbConstants.growerRegistrations,
        where: 'local_id = ?',
        whereArgs: [localId],
      );
      expect(regs.length, equals(1));

      final farms = await db.query(
        DbConstants.growerFarms,
        where: 'registration_id = ?',
        whereArgs: [regs.first['id']],
      );
      expect(farms.length, equals(1));

      final mappings = await db.query(
        DbConstants.idMappings,
        where: 'local_id = ?',
        whereArgs: [localId],
      );
      expect(mappings.length, equals(1));

      print('Complete transaction verified - all related data committed');
    });
  });

  group('Data Persistence Tests', () {
    test('persists data across queries', () async {
      final localId = IdGenerationService.generateLocalId();
      final now = DateTime.now().toIso8601String();

      // Create location first (required by foreign key)
      await createTestLocation(db, 'village-persist', name: 'Persist Village');

      // Insert
      final regId = await db.insert(DbConstants.growerRegistrations, {
        'local_id': localId,
        'first_name': 'Persist',
        'last_name': 'Test',
        'phone_number': '+255700000006',
        'village_id': 'village-persist',
        'sync_status': SyncStatus.pending,
        'created_at': now,
        'updated_at': now,
      });

      // Query multiple times
      for (int i = 0; i < 3; i++) {
        final result = await db.query(
          DbConstants.growerRegistrations,
          where: 'id = ?',
          whereArgs: [regId],
        );
        expect(result.length, equals(1));
        expect(result.first['first_name'], equals('Persist'));
      }

      // Update
      await db.update(
        DbConstants.growerRegistrations,
        {'last_name': 'Updated'},
        where: 'id = ?',
        whereArgs: [regId],
      );

      // Verify update persisted
      final updated = await db.query(
        DbConstants.growerRegistrations,
        where: 'id = ?',
        whereArgs: [regId],
      );
      expect(updated.first['last_name'], equals('Updated'));

      print('Data persistence verified across multiple queries and updates');
    });

    test('counts records accurately', () async {
      final now = DateTime.now().toIso8601String();

      // Create location first (required by foreign key)
      await createTestLocation(db, 'village-count', name: 'Count Village');

      // Insert 10 registrations
      for (int i = 0; i < 10; i++) {
        final localId = IdGenerationService.generateLocalId();
        await db.insert(DbConstants.growerRegistrations, {
          'local_id': localId,
          'first_name': 'Count',
          'last_name': 'Test$i',
          'phone_number': '+25570000200$i',
          'village_id': 'village-count',
          'sync_status': i < 7 ? SyncStatus.pending : SyncStatus.synced,
          'created_at': now,
          'updated_at': now,
        });
      }

      // Count by status
      final pendingCount = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM ${DbConstants.growerRegistrations} WHERE sync_status = ?',
          [SyncStatus.pending],
        ),
      );

      final syncedCount = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM ${DbConstants.growerRegistrations} WHERE sync_status = ?',
          [SyncStatus.synced],
        ),
      );

      expect(pendingCount, greaterThanOrEqualTo(7));
      expect(syncedCount, greaterThanOrEqualTo(3));

      print('Record counts: pending=$pendingCount, synced=$syncedCount');
    });
  });
}
