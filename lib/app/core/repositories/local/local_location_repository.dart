import 'package:sqflite/sqflite.dart';
import 'package:flutter/foundation.dart';
import '../../services/database/database.dart';
import '../../models/sync/sync_models.dart';

/// Repository for location data operations
class LocalLocationRepository {
  final DatabaseService _db;
  LocalLocationRepository([DatabaseService? db])
    : _db = db ?? DatabaseService();

  Future<void> saveLocations(List<LocationModel> locations) async {
    debugPrint(
      '[LocalLocationRepo] Saving ${locations.length} locations to database...',
    );
    final db = await _db.database;
    final batch = db.batch();
    for (final loc in locations) {
      batch.insert(
        DbConstants.locations,
        loc.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
    debugPrint('[LocalLocationRepo] ✅ Saved ${locations.length} locations');
  }

  Future<void> clearAndSaveLocations(List<LocationModel> locations) async {
    debugPrint(
      '[LocalLocationRepo] ========== CLEAR & SAVE LOCATIONS ==========',
    );
    debugPrint('[LocalLocationRepo] 📋 Table: ${DbConstants.locations}');
    debugPrint('[LocalLocationRepo] Clearing existing locations...');
    final db = await _db.database;
    final deleted = await db.delete(DbConstants.locations);
    debugPrint('[LocalLocationRepo] ✅ Deleted $deleted old locations');
    debugPrint(
      '[LocalLocationRepo] Inserting ${locations.length} new locations...',
    );

    // Show sample of first location
    if (locations.isNotEmpty) {
      final sample = locations.first;
      debugPrint(
        '[LocalLocationRepo] ------------------------------------------',
      );
      debugPrint('[LocalLocationRepo] 📊 Sample Location Data (first record):');
      debugPrint('[LocalLocationRepo]   - server_id: ${sample.serverId}');
      debugPrint('[LocalLocationRepo]   - name: ${sample.name}');
      debugPrint('[LocalLocationRepo]   - code: ${sample.code}');
      debugPrint('[LocalLocationRepo]   - level: ${sample.level}');
      debugPrint('[LocalLocationRepo]   - parent_id: ${sample.parentId}');
      debugPrint('[LocalLocationRepo]   - ward_id: ${sample.wardId}');
      debugPrint('[LocalLocationRepo]   - region_id: ${sample.regionId}');
      debugPrint('[LocalLocationRepo]   - level_number: ${sample.levelNumber}');
      debugPrint(
        '[LocalLocationRepo] ------------------------------------------',
      );
    }

    await saveLocations(locations);
    debugPrint('[LocalLocationRepo] ✅ Location sync complete!');
    debugPrint(
      '[LocalLocationRepo] 📊 Total records in ${DbConstants.locations}: ${locations.length}',
    );
  }

  Future<List<LocationModel>> getLocationsByLevel(String level) async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.locations,
      where: 'level = ?',
      whereArgs: [level],
      orderBy: 'name ASC',
    );
    return result.map(LocationModel.fromDbMap).toList();
  }

  Future<List<LocationModel>> getChildLocations(String parentId) async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.locations,
      where: 'parent_id = ?',
      whereArgs: [parentId],
      orderBy: 'name ASC',
    );
    return result.map(LocationModel.fromDbMap).toList();
  }

  Future<LocationModel?> getLocationById(String serverId) async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.locations,
      where: 'server_id = ?',
      whereArgs: [serverId],
      limit: 1,
    );
    return result.isEmpty ? null : LocationModel.fromDbMap(result.first);
  }

  Future<List<LocationModel>> getWards() =>
      getLocationsByLevel(LocationLevel.ward);

  Future<List<LocationModel>> getVillages() =>
      getLocationsByLevel(LocationLevel.village);

  Future<List<LocationModel>> getVillagesByWard(String wardId) async {
    final db = await _db.database;
    final result = await db.query(
      DbConstants.locations,
      where: 'ward_id = ? AND level = ?',
      whereArgs: [wardId, LocationLevel.village],
      orderBy: 'name ASC',
    );
    return result.map(LocationModel.fromDbMap).toList();
  }

  /// Get full hierarchy path for a location
  Future<List<LocationModel>> getHierarchyPath(String locationId) async {
    final location = await getLocationById(locationId);
    if (location == null) return [];

    final path = <LocationModel>[];
    LocationModel? current = location;
    while (current != null) {
      path.insert(0, current);
      if (current.parentId == null) break;
      current = await getLocationById(current.parentId!);
    }
    return path;
  }

  /// Get a comma-separated administrative name path for a selected location.
  ///
  /// Service LOCATION fields submit names, while the profile form keeps using
  /// the selected location ID for its structured applicant location payload.
  Future<String?> getAdministrativeNamePath(String locationId) async {
    final hierarchy = await getHierarchyPath(locationId);
    final names = hierarchy
        .where((location) => _isAdministrativeLevel(location.level))
        .map((location) => location.name.trim())
        .where((name) => name.isNotEmpty)
        .toList();

    return names.isEmpty ? null : names.join(', ');
  }

  /// Resolve a saved service LOCATION value back to its selected village.
  ///
  /// New LOCATION values are persisted as "Region, District, Council, Ward,
  /// Village". Older pending records may still contain only the village ID.
  Future<LocationModel?> resolveAdministrativeVillage(String value) async {
    final storedValue = value.trim();
    if (storedValue.isEmpty) return null;

    if (!storedValue.contains(',')) {
      return getLocationById(storedValue);
    }

    final expectedNames = storedValue
        .split(',')
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toList();
    if (expectedNames.isEmpty) return null;

    final villages = await getLocationsByLevel(LocationLevel.village);
    final matchingNames = expectedNames.map((name) => name.toLowerCase());

    for (final village in villages) {
      if (village.name.trim().toLowerCase() != matchingNames.last) {
        continue;
      }

      final hierarchy = await getHierarchyPath(village.serverId);
      final hierarchyNames = hierarchy
          .where((location) => _isAdministrativeLevel(location.level))
          .map((location) => location.name.trim().toLowerCase())
          .where((name) => name.isNotEmpty)
          .toList();

      if (listEquals(hierarchyNames, matchingNames.toList())) {
        return village;
      }
    }

    return null;
  }

  bool _isAdministrativeLevel(String level) {
    switch (level.toUpperCase()) {
      case LocationLevel.region:
      case LocationLevel.district:
      case LocationLevel.council:
      case LocationLevel.ward:
      case LocationLevel.village:
        return true;
      default:
        return false;
    }
  }

  /// Returns true if the locations table has no records
  Future<bool> isEmpty() async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM ${DbConstants.locations}',
    );
    final count = Sqflite.firstIntValue(result) ?? 0;
    debugPrint('[LocalLocationRepo] isEmpty check: $count records');
    return count == 0;
  }
}
