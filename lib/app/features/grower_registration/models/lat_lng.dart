/// Simple class to represent a latitude/longitude coordinate
/// Uses normalized values (0-1) for offline polygon drawing
class LatLng {
  final double latitude;
  final double longitude;

  const LatLng(this.latitude, this.longitude);

  @override
  String toString() => 'LatLng($latitude, $longitude)';
}
