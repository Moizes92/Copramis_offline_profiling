/// Map Tile Cache Service
/// Manages offline tile caching for OpenStreetMap using FMTC
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_tile_caching/flutter_map_tile_caching.dart';
import 'package:latlong2/latlong.dart';

/// Service for managing offline map tile caching
class MapTileCacheService {
  static const String _defaultStoreName = 'copramis_tiles';
  static const int _defaultMinZoom = 10;
  static const int _defaultMaxZoom = 18;

  static MapTileCacheService? _instance;
  static MapTileCacheService get instance {
    _instance ??= MapTileCacheService._();
    return _instance!;
  }

  MapTileCacheService._();

  bool _isInitialized = false;
  FMTCStore? _store;

  /// Initialize the tile cache backend
  /// Call this once at app startup before using any map features
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      await FMTCObjectBoxBackend().initialise();
      _store = FMTCStore(_defaultStoreName);
      await _store!.manage.create();
      _isInitialized = true;
      debugPrint('[MapTileCache] ✅ Tile cache initialized');
    } catch (e) {
      debugPrint('[MapTileCache] ❌ Failed to initialize: $e');
      rethrow;
    }
  }

  /// Get the tile store for use with FlutterMap
  FMTCStore get store {
    if (!_isInitialized || _store == null) {
      throw StateError(
        'MapTileCacheService not initialized. Call initialize() first.',
      );
    }
    return _store!;
  }

  /// Check if initialized
  bool get isInitialized => _isInitialized;

  /// Get tile provider for FlutterMap TileLayer
  /// Falls back to network if cache miss
  FMTCTileProvider getTileProvider() {
    return store.getTileProvider(
      settings: FMTCTileProviderSettings(
        behavior: CacheBehavior.cacheFirst,
        cachedValidDuration: const Duration(days: 30),
      ),
    );
  }

  /// Cache tiles for a circular region around a point
  ///
  /// [center] - Center point of the region
  /// [radiusKm] - Radius in kilometers to cache
  /// [onProgress] - Progress callback (0.0 to 1.0)
  Future<void> cacheRegion({
    required LatLng center,
    double radiusKm = 5.0,
    void Function(double progress)? onProgress,
  }) async {
    if (!_isInitialized) {
      debugPrint('[MapTileCache] ⚠️ Not initialized, skipping cache');
      return;
    }

    try {
      final region = CircleRegion(center, radiusKm * 1000); // Convert to meters

      final downloadableRegion = region.toDownloadable(
        minZoom: _defaultMinZoom,
        maxZoom: _defaultMaxZoom,
        options: TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        ),
      );

      final tileCount = await store.download.check(downloadableRegion);
      debugPrint('[MapTileCache] 📦 Downloading ~$tileCount tiles for region');

      await store.download
          .startForeground(
            region: downloadableRegion,
            parallelThreads: 3,
            maxBufferLength: 100,
            skipExistingTiles: true,
          )
          .listen((progress) {
            final percent = progress.percentageProgress / 100;
            onProgress?.call(percent);
            if (progress.isComplete) {
              debugPrint('[MapTileCache] ✅ Region cached successfully');
            }
          })
          .asFuture();
    } catch (e) {
      debugPrint('[MapTileCache] ❌ Failed to cache region: $e');
    }
  }

  /// Cache tiles for a rectangular bounding box
  ///
  /// [northWest] - Northwest corner of bounding box
  /// [southEast] - Southeast corner of bounding box
  Future<void> cacheBoundingBox({
    required LatLng northWest,
    required LatLng southEast,
    void Function(double progress)? onProgress,
  }) async {
    if (!_isInitialized) return;

    try {
      final region = RectangleRegion(LatLngBounds(northWest, southEast));

      final downloadableRegion = region.toDownloadable(
        minZoom: _defaultMinZoom,
        maxZoom: _defaultMaxZoom,
        options: TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        ),
      );

      await store.download
          .startForeground(
            region: downloadableRegion,
            parallelThreads: 3,
            maxBufferLength: 100,
            skipExistingTiles: true,
          )
          .listen((progress) {
            onProgress?.call(progress.percentageProgress / 100);
          })
          .asFuture();
    } catch (e) {
      debugPrint('[MapTileCache] ❌ Failed to cache bounding box: $e');
    }
  }

  /// Get cache statistics
  Future<CacheStats> getCacheStats() async {
    if (!_isInitialized) {
      return const CacheStats(tileCount: 0, sizeBytes: 0);
    }

    try {
      final stats = await store.stats.all;
      return CacheStats(tileCount: stats.length, sizeBytes: stats.size.toInt());
    } catch (e) {
      return const CacheStats(tileCount: 0, sizeBytes: 0);
    }
  }

  /// Clear all cached tiles
  Future<void> clearCache() async {
    if (!_isInitialized) return;

    try {
      await store.manage.reset();
      debugPrint('[MapTileCache] 🗑️ Cache cleared');
    } catch (e) {
      debugPrint('[MapTileCache] ❌ Failed to clear cache: $e');
    }
  }
}

/// Cache statistics model
class CacheStats {
  final int tileCount;
  final int sizeBytes;

  const CacheStats({required this.tileCount, required this.sizeBytes});

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
