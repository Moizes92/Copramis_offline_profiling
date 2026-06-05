import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../../models/local/id_mapping_model.dart';
import '../../models/local/registration_session_model.dart';
import '../../services/database/database.dart';
import '../../services/id_generation_service.dart';

/// Repository for local grower registration CRUD operations.
///
/// Manages registrations, farms, documents, and dynamic fields with
/// full offline support, UUID tracking, and transaction-based integrity.
class LocalRegistrationRepository {
  final DatabaseService _db;

  LocalRegistrationRepository([DatabaseService? db])
    : _db = db ?? DatabaseService();

  /// Saves a complete grower registration with all related data.
  ///
  /// Creates a registration with associated farms, documents, and dynamic
  /// field responses in a single atomic transaction. Automatically generates
  /// UUIDs for offline tracking and creates ID mappings for sync.
  ///
  /// Parameters:
  /// - [profile]: Profile data including name, phone, village ID
  /// - [farms]: List of farm records with boundaries and crops
  /// - [documents]: Optional list of uploaded documents
  /// - [dynamicFields]: Optional list of dynamic form field responses
  /// - [sessionId]: Optional session ID for batch tracking
  /// - [agentId]: Optional agent ID for ownership tracking
  /// - [certificateId]: Optional certificate ID for agent validation
  ///
  /// Returns the local database ID of the created registration.
  ///
  /// Throws a DatabaseException if the transaction fails.
  Future<int> saveRegistration({
    required Map<String, dynamic> profile,
    required List<Map<String, dynamic>> farms,
    List<Map<String, dynamic>>? documents,
    List<Map<String, dynamic>>? dynamicFields,
    String? sessionId,
    String? agentId,
    String? certificateId,
  }) async {
    final db = await _db.database;

    try {
      return await db.transaction((txn) async {
        final now = DateTime.now().toIso8601String();
        final localId = IdGenerationService.generateLocalId();
        final effectiveSessionId =
            sessionId ?? IdGenerationService.generateSessionId();

        // 1. Insert registration with UUID
        final regId = await txn.insert(DbConstants.growerRegistrations, {
          'local_id': localId,
          ...profile,
          'sync_status': SyncStatus.pending,
          'session_id': effectiveSessionId,
          'created_at': now,
          'updated_at': now,
        });

        // 2. Create ID mapping for registration
        final regMapping = IdMappingModel.forInsert(
          localId: localId,
          entityType: EntityType.registration,
          entityLocalPk: regId,
        );
        await txn.insert(
          DbConstants.idMappings,
          IdMappingModel.toDbMap(regMapping),
        );

        // 3. Insert farms
        for (final farm in farms) {
          await txn.insert(DbConstants.growerFarms, {
            'local_id': IdGenerationService.generateLocalId(),
            ...farm,
            'registration_id': regId,
            'boundary_points': farm['boundary_points'] is List
                ? jsonEncode(farm['boundary_points'])
                : farm['boundary_points'],
            'crops': farm['crops'] is List
                ? jsonEncode(farm['crops'])
                : farm['crops'],
            'created_at': now,
          });
        }

        // 4. Insert documents
        if (documents != null && documents.isNotEmpty) {
          for (final doc in documents) {
            await txn.insert(DbConstants.growerDocuments, {
              ...doc,
              'registration_id': regId,
              'created_at': now,
            });
          }
        }

        // 5. Insert dynamic fields
        if (dynamicFields != null && dynamicFields.isNotEmpty) {
          for (final field in dynamicFields) {
            await txn.insert(DbConstants.growerDynamicFields, {
              ...field,
              'registration_id': regId,
              'created_at': now,
            });
          }
        }

        // 6. Add to sync queue
        await txn.insert(DbConstants.syncQueue, {
          'registration_id': regId,
          'status': SyncStatus.pending,
          'session_id': effectiveSessionId,
          'created_at': now,
        });

        // 7. Update or create session
        await _updateSessionCount(
          txn,
          effectiveSessionId,
          agentId,
          certificateId,
        );

        return regId;
      });
    } catch (e) {
      throw DatabaseException('Failed to save registration: $e');
    }
  }

  /// Updates or creates a registration session record.
  ///
  /// Increments total_registrations count for existing sessions or
  /// creates a new active session if it doesn't exist.
  Future<void> _updateSessionCount(
    Transaction txn,
    String sessionId,
    String? agentId,
    String? certificateId,
  ) async {
    final existing = await txn.query(
      DbConstants.registrationSessions,
      where: 'session_id = ?',
      whereArgs: [sessionId],
      limit: 1,
    );

    if (existing.isEmpty) {
      // Create new session
      final session = RegistrationSessionModel.createNew(
        sessionId: sessionId,
        agentId: agentId,
        certificateId: certificateId,
      );
      await txn.insert(
        DbConstants.registrationSessions,
        RegistrationSessionModel.toDbMap(
          session.copyWith(totalRegistrations: 1),
        ),
      );
    } else {
      // Update existing session
      final currentCount = existing.first['total_registrations'] as int? ?? 0;
      await txn.update(
        DbConstants.registrationSessions,
        {'total_registrations': currentCount + 1},
        where: 'session_id = ?',
        whereArgs: [sessionId],
      );
    }
  }

  /// Retrieves all pending registrations awaiting sync.
  ///
  /// Returns registrations ordered by creation time (oldest first)
  /// for FIFO processing in the sync queue.
  Future<List<Map<String, dynamic>>> getPendingRegistrations() async {
    final db = await _db.database;
    // Include PENDING and SYNCING (crash-stuck) records.
    // ERROR records are excluded — they require the agent to fix them
    // via GrowerFixPage first, which resets their status back to PENDING.
    return await db.rawQuery(
      'SELECT * FROM ${DbConstants.growerRegistrations} '
      "WHERE sync_status IN ('${SyncStatus.pending}', '${SyncStatus.syncing}') "
      'ORDER BY created_at ASC',
    );
  }

  /// Resets any registration stuck in SYNCING state back to PENDING.
  /// Called at the start of every push sync to recover from a previous
  /// app kill / force-close that interrupted an in-progress upload.
  Future<void> resetStuckSyncingToPending() async {
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      DbConstants.growerRegistrations,
      {'sync_status': SyncStatus.pending, 'updated_at': now},
      where: 'sync_status = ?',
      whereArgs: [SyncStatus.syncing],
    );
  }

  /// Retrieves all registrations across all sync statuses.
  ///
  /// Returns registrations ordered by creation time (newest first)
  /// for display in UI lists and reports.
  Future<List<Map<String, dynamic>>> getAllRegistrations() async {
    final db = await _db.database;
    return await db.query(
      DbConstants.growerRegistrations,
      orderBy: 'created_at DESC',
    );
  }

  /// Retrieves all registrations with their farm counts.
  ///
  /// Returns registrations with an additional 'farm_count' field,
  /// ordered by creation time (newest first).
  Future<List<Map<String, dynamic>>> getAllRegistrationsWithFarmCount() async {
    final db = await _db.database;
    return await db.rawQuery('''
      SELECT
        r.id,
        r.first_name,
        r.last_name,
        r.phone_number,
        r.email,
        r.address,
        r.sync_status,
        r.created_at,
        COUNT(f.id) AS farm_count
      FROM ${DbConstants.growerRegistrations} r
      LEFT JOIN ${DbConstants.growerFarms} f ON f.registration_id = r.id
      GROUP BY r.id
      ORDER BY r.created_at DESC
    ''');
  }

  /// Retrieves the total number of locally stored registrations.
  Future<int> getTotalCount() async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM ${DbConstants.growerRegistrations}',
    );
    return result.first['count'] as int? ?? 0;
  }

  /// Retrieves a complete registration with all related data.
  ///
  /// Includes farms, documents, and dynamic field responses in a single
  /// composite object. Returns null if registration not found.
  ///
  /// Parameter:
  /// - [id]: The local database ID of the registration
  ///
  /// Returns a map with registration data and nested lists for related entities.
  Future<Map<String, dynamic>?> getRegistrationWithDetails(int id) async {
    final db = await _db.database;
    final reg = await db.query(
      DbConstants.growerRegistrations,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (reg.isEmpty) return null;

    final farms = await db.query(
      DbConstants.growerFarms,
      where: 'registration_id = ?',
      whereArgs: [id],
    );
    final docs = await db.rawQuery(
      '''
      SELECT gd.id, gd.registration_id, gd.document_type_id,
             gd.file_name, gd.file_path, gd.mime_type, gd.file_size, gd.created_at,
             COALESCE(rd.name, gd.document_type_id) AS document_name
      FROM ${DbConstants.growerDocuments} gd
      LEFT JOIN ${DbConstants.requiredDocuments} rd ON gd.document_type_id = rd.server_id
      WHERE gd.registration_id = ?
    ''',
      [id],
    );
    final fields = await db.rawQuery(
      '''
      SELECT gdf.id, gdf.registration_id, gdf.field_id,
             gdf.field_value, gdf.created_at,
             rf.service_id, rf.name as field_name,
             rf.field_type, rf.field_options
      FROM ${DbConstants.growerDynamicFields} gdf
      LEFT JOIN ${DbConstants.requiredFields} rf ON gdf.field_id = rf.server_id
      WHERE gdf.registration_id = ?
    ''',
      [id],
    );

    final applicantType =
        reg.first['applicant_type'] as String? ?? 'INDIVIDUAL';
    final requiredDocuments = await db.query(
      DbConstants.requiredDocuments,
      where: 'document_type = ?',
      whereArgs: [applicantType],
      orderBy: 'name ASC',
    );

    // Enrich registration with village + ward names
    final regVillageId = reg.first['village_id'] as String?;
    final regLocation = await _lookupVillageAndWard(db, regVillageId);

    // Enrich each farm with its own village + ward names
    final enrichedFarms = await Future.wait(
      farms.map((farm) async {
        final farmVillageId = farm['village_id'] as String?;
        final farmLoc = await _lookupVillageAndWard(db, farmVillageId);
        return <String, dynamic>{...farm, ...farmLoc};
      }),
    );

    return {
      ...reg.first,
      ...regLocation,
      'farms': enrichedFarms,
      'documents': docs,
      'required_documents': requiredDocuments,
      'dynamic_fields': fields,
    };
  }

  /// Looks up the village name, parent ward name, and parent ward server_id
  /// for a given location server_id.
  Future<Map<String, dynamic>> _lookupVillageAndWard(
    Database db,
    String? villageServerId,
  ) async {
    if (villageServerId == null || villageServerId.isEmpty) {
      return {'village_name': '', 'ward_name': '', 'ward_id': ''};
    }
    final villages = await db.query(
      DbConstants.locations,
      where: 'server_id = ?',
      whereArgs: [villageServerId],
      limit: 1,
    );
    if (villages.isEmpty) {
      return {'village_name': '', 'ward_name': '', 'ward_id': ''};
    }

    final village = villages.first;
    final villageName = village['name'] as String? ?? '';
    final wardServerId = village['ward_id'] as String?;

    String wardName = '';
    if (wardServerId != null && wardServerId.isNotEmpty) {
      final wards = await db.query(
        DbConstants.locations,
        columns: ['name'],
        where: 'server_id = ?',
        whereArgs: [wardServerId],
        limit: 1,
      );
      if (wards.isNotEmpty) {
        wardName = wards.first['name'] as String? ?? '';
      }
    }
    return {
      'village_name': villageName,
      'ward_name': wardName,
      'ward_id': wardServerId ?? '',
    };
  }

  /// Lightweight variant of [getRegistrationWithDetails] for the fix page.
  ///
  /// Key differences from the full method:
  /// - **No farm data** — the fix page only edits profile/fields/documents.
  /// - **Blob guard** — `field_value` entries longer than 500 chars (base64
  ///   photos stored as dynamic-field values) are returned as NULL instead of
  ///   being transferred through the platform channel. Transferring a 4 MB
  ///   base64 string via sqflite's StandardMessageCodec blocks the Dart main
  ///   isolate and is the primary cause of the 40+ frame freeze on first open.
  /// - **Parallel queries** — the three independent list queries are dispatched
  ///   in a single [Future.wait] to minimise total round-trip time.
  Future<Map<String, dynamic>?> getRegistrationForFix(int id) async {
    final db = await _db.database;
    final reg = await db.query(
      DbConstants.growerRegistrations,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (reg.isEmpty) return null;

    final applicantType =
        reg.first['applicant_type'] as String? ?? 'INDIVIDUAL';
    final regVillageId = reg.first['village_id'] as String?;

    // Run the three independent list queries in parallel.
    final queryResults = await Future.wait<List<Map<String, dynamic>>>([
      // 1. Uploaded documents (metadata only — file_path/base64 not selected)
      db.rawQuery(
        '''
        SELECT gd.id, gd.registration_id, gd.document_type_id,
               gd.file_name, gd.mime_type, gd.file_size, gd.created_at,
               COALESCE(rd.name, gd.document_type_id) AS document_name
        FROM ${DbConstants.growerDocuments} gd
        LEFT JOIN ${DbConstants.requiredDocuments} rd
               ON gd.document_type_id = rd.server_id
        WHERE gd.registration_id = ?
        ''',
        [id],
      ),
      // 2. Dynamic fields — large values (photos) clamped to NULL so the
      //    platform-channel codec never has to deserialise multi-MB strings.
      db.rawQuery(
        '''
        SELECT gdf.id, gdf.registration_id, gdf.field_id,
               CASE WHEN LENGTH(COALESCE(gdf.field_value, '')) > 500
                    THEN NULL
                    ELSE gdf.field_value
               END AS field_value,
               gdf.created_at,
               rf.service_id, rf.name AS field_name,
               rf.field_type, rf.field_options
        FROM ${DbConstants.growerDynamicFields} gdf
        LEFT JOIN ${DbConstants.requiredFields} rf
               ON gdf.field_id = rf.server_id
        WHERE gdf.registration_id = ?
        ''',
        [id],
      ),
      // 3. Required documents list for this applicant type
      db.query(
        DbConstants.requiredDocuments,
        where: 'document_type = ?',
        whereArgs: [applicantType],
        orderBy: 'name ASC',
      ),
    ]);

    final docs = queryResults[0];
    final fields = queryResults[1];
    final requiredDocuments = queryResults[2];

    // Registration location lookup (ward + village names)
    final regLocation = await _lookupVillageAndWard(db, regVillageId);

    return {
      ...reg.first,
      ...regLocation,
      'farms': <Map<String, dynamic>>[],
      'documents': docs,
      'required_documents': requiredDocuments,
      'dynamic_fields': fields,
    };
  }

  /// Updates sync status and ID mappings after successful/failed sync.
  ///
  /// When [status] is SYNCED, updates the ID mapping table with the
  /// server-assigned ID for future reference lookups.
  ///
  /// Parameters:
  /// - [id]: Local database ID of the registration
  /// - [status]: New sync status (PENDING, SYNCING, SYNCED, ERROR)
  /// - [serverId]: Server-assigned ID (required when status is SYNCED)
  /// - [error]: Error message (optional, for ERROR status)

  /// Updates a PENDING registration in-place (edit flow).
  ///
  /// Overwrites profile columns, then replaces farms, documents, and
  /// dynamic fields with the freshly-collected data. sync_status stays
  /// PENDING so the record is re-queued for the next push.
  Future<void> updateRegistration(
    int id, {
    required Map<String, dynamic> profile,
    required List<Map<String, dynamic>> farms,
    List<Map<String, dynamic>>? documents,
    List<Map<String, dynamic>>? dynamicFields,
  }) async {
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      // 1. Update profile columns only (preserve local_id, sync_status, etc.)
      await txn.update(
        DbConstants.growerRegistrations,
        {...profile, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [id],
      );

      // 2. Replace farms
      await txn.delete(
        DbConstants.growerFarms,
        where: 'registration_id = ?',
        whereArgs: [id],
      );
      for (final farm in farms) {
        await txn.insert(DbConstants.growerFarms, {
          'local_id': IdGenerationService.generateLocalId(),
          ...farm,
          'registration_id': id,
          'boundary_points': farm['boundary_points'] is List
              ? jsonEncode(farm['boundary_points'])
              : farm['boundary_points'],
          'crops': farm['crops'] is List
              ? jsonEncode(farm['crops'])
              : farm['crops'],
          'created_at': now,
        });
      }

      // 3. Replace documents (only if the caller supplied new data)
      if (documents != null) {
        await txn.delete(
          DbConstants.growerDocuments,
          where: 'registration_id = ?',
          whereArgs: [id],
        );
        for (final doc in documents) {
          await txn.insert(DbConstants.growerDocuments, {
            ...doc,
            'registration_id': id,
            'created_at': now,
          });
        }
      }

      // 4. Replace dynamic fields
      if (dynamicFields != null) {
        await txn.delete(
          DbConstants.growerDynamicFields,
          where: 'registration_id = ?',
          whereArgs: [id],
        );
        for (final field in dynamicFields) {
          await txn.insert(DbConstants.growerDynamicFields, {
            ...field,
            'registration_id': id,
            'created_at': now,
          });
        }
      }
    });
  }

  /// Returns stored documents for a registration including the base64 content
  /// (file_path column). Used during the edit-load phase to restore
  /// [uploadedDocumentsProvider] without losing existing attachments.
  Future<List<Map<String, dynamic>>> getDocumentsWithContent(int id) async {
    final db = await _db.database;
    return db.query(
      DbConstants.growerDocuments,
      columns: [
        'document_type_id',
        'file_name',
        'file_path',
        'mime_type',
        'file_size',
      ],
      where: 'registration_id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateSyncStatus(
    int id,
    String status, {
    String? serverId,
    String? error,
  }) async {
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      // Update registration
      await txn.update(
        DbConstants.growerRegistrations,
        {
          'sync_status': status,
          'server_id': serverId,
          'error_message': error,
          'updated_at': now,
        }..removeWhere((key, value) => value == null),
        where: 'id = ?',
        whereArgs: [id],
      );

      // Update sync queue
      await txn.update(
        DbConstants.syncQueue,
        {
          'status': status,
          'error_message': error,
          'last_attempt': now,
          if (status == SyncStatus.synced) 'retry_count': 0,
        },
        where: 'registration_id = ?',
        whereArgs: [id],
      );

      if (status == SyncStatus.syncing) {
        await txn.rawUpdate(
          'UPDATE ${DbConstants.syncQueue} '
          'SET retry_count = retry_count + 1 '
          'WHERE registration_id = ?',
          [id],
        );
      }

      // Update ID mapping if synced successfully
      if (status == SyncStatus.synced && serverId != null) {
        await txn.update(
          DbConstants.idMappings,
          {
            'server_id': serverId,
            'sync_status': MappingSyncStatus.mapped,
            'synced_at': now,
          },
          where: 'entity_type = ? AND entity_local_pk = ?',
          whereArgs: [EntityType.registration, id],
        );

        // Update session synced count
        final reg = await txn.query(
          DbConstants.growerRegistrations,
          columns: ['session_id'],
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (reg.isNotEmpty && reg.first['session_id'] != null) {
          final sessionId = reg.first['session_id'] as String;
          await txn.rawUpdate(
            'UPDATE ${DbConstants.registrationSessions} '
            'SET synced_count = synced_count + 1 '
            'WHERE session_id = ?',
            [sessionId],
          );
        }
      }
    });
  }

  /// Retrieves the count of pending registrations.
  ///
  /// Useful for displaying sync queue status and progress indicators.
  Future<int> getPendingCount() async {
    final db = await _db.database;
    // Count PENDING + SYNCING (crash-stuck) only.
    // ERROR records are shown separately in the "Failed" card and must be
    // fixed by the agent before they re-enter the pending queue.
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM ${DbConstants.growerRegistrations} '
      "WHERE sync_status IN ('${SyncStatus.pending}', '${SyncStatus.syncing}')",
    );
    return result.first['count'] as int? ?? 0;
  }

  /// Retrieves registrations that have ERROR status (failed server-side validation).
  Future<List<Map<String, dynamic>>> getErrorRegistrations() async {
    final db = await _db.database;
    return await db.rawQuery('''
      SELECT r.*, 
        (SELECT COUNT(*) FROM ${DbConstants.growerFarms} f WHERE f.registration_id = r.id) as farm_count
      FROM ${DbConstants.growerRegistrations} r
      WHERE r.sync_status = '${SyncStatus.error}'
      ORDER BY r.updated_at DESC
    ''');
  }

  /// Retrieves the count of successfully synced registrations.
  ///
  /// Useful for analytics and completed work tracking.
  Future<int> getSyncedCount() async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM ${DbConstants.growerRegistrations} WHERE sync_status = ?',
      [SyncStatus.synced],
    );
    return result.first['count'] as int? ?? 0;
  }

  /// Retrieves detailed session information with progress.
  ///
  /// Returns null if session not found.
  Future<RegistrationSessionModel?> getSession(String sessionId) async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.registrationSessions,
      where: 'session_id = ?',
      whereArgs: [sessionId],
      limit: 1,
    );

    if (result.isEmpty) return null;
    return RegistrationSessionModel.fromDbMap(result.first);
  }

  /// Retrieves all active sessions for the current agent.
  ///
  /// Ordered by start time (newest first).
  Future<List<RegistrationSessionModel>> getActiveSessions() async {
    final db = await _db.database;
    final results = await db.query(
      DbConstants.registrationSessions,
      where: 'status = ?',
      whereArgs: [SessionStatus.active],
      orderBy: 'started_at DESC',
    );

    return results.map(RegistrationSessionModel.fromDbMap).toList();
  }

  /// Marks a session as completed.
  ///
  /// Should be called when agent finishes field visit or explicitly
  /// ends a registration batch.
  Future<void> completeSession(String sessionId) async {
    final db = await _db.database;
    await db.update(
      DbConstants.registrationSessions,
      {
        'status': SessionStatus.completed,
        'completed_at': DateTime.now().toIso8601String(),
      },
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
  }

  /// Retrieves registrations by local ID (UUID).
  ///
  /// Useful for conflict resolution and duplicate detection.
  Future<Map<String, dynamic>?> getRegistrationByLocalId(String localId) async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.growerRegistrations,
      where: 'local_id = ?',
      whereArgs: [localId],
      limit: 1,
    );

    return result.isNotEmpty ? result.first : null;
  }

  /// Retrieves the server ID for a given local ID.
  ///
  /// Returns null if not yet synced.
  Future<String?> getServerIdForLocal(String localId) async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.idMappings,
      columns: ['server_id'],
      where: 'local_id = ? AND sync_status = ?',
      whereArgs: [localId, MappingSyncStatus.mapped],
      limit: 1,
    );

    if (result.isEmpty) return null;
    return result.first['server_id'] as String?;
  }

  /// Updates the profile fields of an ERROR-status registration and resets
  /// it to PENDING so it will be included in the next push sync.
  ///
  /// Only non-null values in [profileData] are written; the sync_status is
  /// always reset to PENDING and error_message is always cleared.
  Future<void> updateRegistrationProfile(
    int id,
    Map<String, dynamic> profileData,
  ) async {
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();

    // Build update map from provided profile fields (skip nulls)
    final updateMap = <String, dynamic>{};
    for (final entry in profileData.entries) {
      if (entry.value != null) {
        updateMap[entry.key] = entry.value;
      }
    }
    // Always reset status and clear the backend error message
    updateMap['sync_status'] = SyncStatus.pending;
    updateMap['error_message'] = null;
    updateMap['updated_at'] = now;

    await db.transaction((txn) async {
      await txn.update(
        DbConstants.growerRegistrations,
        updateMap,
        where: 'id = ?',
        whereArgs: [id],
      );
      // Reset the sync_queue entry as well so it joins the next push batch
      await txn.update(
        DbConstants.syncQueue,
        {
          'status': SyncStatus.pending,
          'error_message': null,
          'last_attempt': now,
        },
        where: 'registration_id = ?',
        whereArgs: [id],
      );
    });
  }

  /// Permanently deletes a single farm record from the local DB.
  /// Call this before [updateRegistrationProfile] when the user removes a farm
  /// in the fix form.
  Future<void> deleteGrowerFarm(int farmId) async {
    final db = await _db.database;
    await db.delete(
      DbConstants.growerFarms,
      where: 'id = ?',
      whereArgs: [farmId],
    );
  }

  /// Updates the field_value for each dynamic field belonging to a registration.
  /// Called from GrowerFixPage when the agent corrects service field values.
  /// Each key in [fieldValues] is the field_id (server UUID); value is the new text.
  Future<void> updateDynamicFieldValues(
    int registrationId,
    Map<String, String> fieldValues,
  ) async {
    if (fieldValues.isEmpty) return;
    final db = await _db.database;
    await db.transaction((txn) async {
      for (final entry in fieldValues.entries) {
        await txn.update(
          DbConstants.growerDynamicFields,
          {'field_value': entry.value},
          where: 'registration_id = ? AND field_id = ?',
          whereArgs: [registrationId, entry.key],
        );
      }
    });
  }

  /// Inserts or replaces a grower document for the fix flow.
  ///
  /// Deletes any existing row for [registrationId] + [documentTypeId] then
  /// inserts the new file (base64-encoded content stored in [base64Content]).
  Future<void> upsertGrowerDocument(
    int registrationId, {
    required String documentTypeId,
    required String fileName,
    required String base64Content,
    String? mimeType,
    int? fileSize,
  }) async {
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.delete(
        DbConstants.growerDocuments,
        where: 'registration_id = ? AND document_type_id = ?',
        whereArgs: [registrationId, documentTypeId],
      );
      await txn.insert(DbConstants.growerDocuments, {
        'registration_id': registrationId,
        'document_type_id': documentTypeId,
        'file_name': fileName,
        'file_path': base64Content,
        'mime_type': mimeType,
        'file_size': fileSize,
        'created_at': now,
      });
    });
  }
}

/// Custom exception for database operations
class DatabaseException implements Exception {
  final String message;
  DatabaseException(this.message);

  @override
  String toString() => 'DatabaseException: $message';
}
