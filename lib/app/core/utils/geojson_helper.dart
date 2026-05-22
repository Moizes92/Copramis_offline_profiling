/// GeoJSON Helper Utility
/// Converts boundary points to GeoJSON polygon format
library;

import 'dart:convert';

/// Helper class for GeoJSON operations
class GeoJsonHelper {
  GeoJsonHelper._();

  /// Convert list of boundary points to GeoJSON Polygon format
  ///
  /// The first coordinate is automatically duplicated as the last
  /// to close the polygon as required by GeoJSON spec (RFC 7946)
  ///
  /// Note: GeoJSON uses [longitude, latitude] order (opposite of typical lat/lng)
  ///
  /// Example output:
  /// ```json
  /// {
  ///   "type": "Polygon",
  ///   "coordinates": [
  ///     [
  ///       [34.7890, -6.1230],
  ///       [34.7900, -6.1230],
  ///       [34.7900, -6.1220],
  ///       [34.7890, -6.1220],
  ///       [34.7890, -6.1230]  // First point duplicated to close
  ///     ]
  ///   ]
  /// }
  /// ```
  static Map<String, dynamic> toPolygonGeoJson(
    List<Map<String, double>> points,
  ) {
    if (points.isEmpty) {
      return {
        'type': 'Polygon',
        'coordinates': [<List<double>>[]],
      };
    }

    // Convert to [longitude, latitude] coordinate arrays (GeoJSON order)
    final coordinates = points.map((point) {
      return [
        point['longitude'] ?? point['lng'] ?? 0.0,
        point['latitude'] ?? point['lat'] ?? 0.0,
      ];
    }).toList();

    // Duplicate first coordinate as last to close the polygon
    if (coordinates.isNotEmpty) {
      coordinates.add(List<double>.from(coordinates.first));
    }

    return {
      'type': 'Polygon',
      'coordinates': [coordinates],
    };
  }

  /// Convert boundary points with latitude/longitude fields to GeoJSON
  static Map<String, dynamic> fromBoundaryPoints(
    List<BoundaryPointData> points,
  ) {
    final pointMaps = points
        .map((p) => {'latitude': p.latitude, 'longitude': p.longitude})
        .toList();
    return toPolygonGeoJson(pointMaps);
  }

  /// Convert GeoJSON string to Map
  static Map<String, dynamic>? parseGeoJson(String? geoJsonString) {
    if (geoJsonString == null || geoJsonString.isEmpty) return null;

    try {
      return jsonDecode(geoJsonString) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

  /// Convert GeoJSON Map to JSON string
  static String toJsonString(Map<String, dynamic> geoJson) {
    return jsonEncode(geoJson);
  }

  /// Extract boundary points from GeoJSON Polygon
  /// Returns list of [latitude, longitude] pairs (reversed from GeoJSON order)
  static List<BoundaryPointData> extractPoints(Map<String, dynamic>? geoJson) {
    if (geoJson == null) return [];

    final type = geoJson['type'] as String?;
    if (type != 'Polygon') return [];

    final coordinates = geoJson['coordinates'] as List<dynamic>?;
    if (coordinates == null || coordinates.isEmpty) return [];

    final ring = coordinates.first as List<dynamic>?;
    if (ring == null || ring.isEmpty) return [];

    // Exclude last point (it's the duplicate closing point)
    final pointCount = ring.length > 1 ? ring.length - 1 : ring.length;

    return List.generate(pointCount, (i) {
      final coord = ring[i] as List<dynamic>;
      return BoundaryPointData(
        latitude: (coord[1] as num).toDouble(), // GeoJSON is [lng, lat]
        longitude: (coord[0] as num).toDouble(),
      );
    });
  }

  /// Calculate the center point of a polygon
  static BoundaryPointData? calculateCenter(List<BoundaryPointData> points) {
    if (points.isEmpty) return null;

    double sumLat = 0;
    double sumLng = 0;

    for (final point in points) {
      sumLat += point.latitude;
      sumLng += point.longitude;
    }

    return BoundaryPointData(
      latitude: sumLat / points.length,
      longitude: sumLng / points.length,
    );
  }

  /// Calculate bounding box of points
  static BoundingBox? calculateBounds(List<BoundaryPointData> points) {
    if (points.isEmpty) return null;

    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;

    for (final point in points) {
      if (point.latitude < minLat) minLat = point.latitude;
      if (point.latitude > maxLat) maxLat = point.latitude;
      if (point.longitude < minLng) minLng = point.longitude;
      if (point.longitude > maxLng) maxLng = point.longitude;
    }

    return BoundingBox(
      minLatitude: minLat,
      maxLatitude: maxLat,
      minLongitude: minLng,
      maxLongitude: maxLng,
    );
  }
}

/// Simple boundary point data class
class BoundaryPointData {
  final double latitude;
  final double longitude;

  const BoundaryPointData({required this.latitude, required this.longitude});

  Map<String, double> toMap() => {'latitude': latitude, 'longitude': longitude};

  @override
  String toString() => 'BoundaryPointData($latitude, $longitude)';
}

/// Bounding box for a set of points
class BoundingBox {
  final double minLatitude;
  final double maxLatitude;
  final double minLongitude;
  final double maxLongitude;

  const BoundingBox({
    required this.minLatitude,
    required this.maxLatitude,
    required this.minLongitude,
    required this.maxLongitude,
  });

  BoundaryPointData get center => BoundaryPointData(
    latitude: (minLatitude + maxLatitude) / 2,
    longitude: (minLongitude + maxLongitude) / 2,
  );

  BoundaryPointData get northWest =>
      BoundaryPointData(latitude: maxLatitude, longitude: minLongitude);

  BoundaryPointData get southEast =>
      BoundaryPointData(latitude: minLatitude, longitude: maxLongitude);
}
