import 'package:geolocator/geolocator.dart';

/// Service for handling location permissions and GPS capture
class LocationService {
  /// Check if location services are enabled and request permissions if needed
  static Future<LocationResult> getCurrentLocation() async {
    // Check if location services are enabled
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationResult.error(
        'Location services are disabled. Please enable them.',
      );
    }

    // Check and request permission
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return LocationResult.error('Location permission denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return LocationResult.error(
        'Location permissions are permanently denied',
      );
    }

    try {
      // Get current location
      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        ),
      );

      return LocationResult.success(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (e) {
      return LocationResult.error('Failed to capture location: $e');
    }
  }
}

/// Result class for location operations
class LocationResult {
  final double? latitude;
  final double? longitude;
  final String? error;
  final bool isSuccess;

  LocationResult._({
    this.latitude,
    this.longitude,
    this.error,
    required this.isSuccess,
  });

  factory LocationResult.success({
    required double latitude,
    required double longitude,
  }) {
    return LocationResult._(
      latitude: latitude,
      longitude: longitude,
      isSuccess: true,
    );
  }

  factory LocationResult.error(String error) {
    return LocationResult._(error: error, isSuccess: false);
  }
}
