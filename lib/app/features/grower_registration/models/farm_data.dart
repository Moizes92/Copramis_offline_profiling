import 'package:copramis_tool/app/features/grower_registration/models/lat_lng.dart';

/// Farm data state model
class FarmData {
  final double farmSize;
  final String sizeUnit;
  final int coconutTrees;
  final String farmLocation;
  final List<LatLng> boundaryPoints;

  const FarmData({
    this.farmSize = 0.0,
    this.sizeUnit = 'Acres',
    this.coconutTrees = 0,
    this.farmLocation = '',
    this.boundaryPoints = const [],
  });

  FarmData copyWith({
    double? farmSize,
    String? sizeUnit,
    int? coconutTrees,
    String? farmLocation,
    List<LatLng>? boundaryPoints,
  }) {
    return FarmData(
      farmSize: farmSize ?? this.farmSize,
      sizeUnit: sizeUnit ?? this.sizeUnit,
      coconutTrees: coconutTrees ?? this.coconutTrees,
      farmLocation: farmLocation ?? this.farmLocation,
      boundaryPoints: boundaryPoints ?? this.boundaryPoints,
    );
  }

  bool get isValid =>
      farmSize > 0 &&
      coconutTrees > 0 &&
      farmLocation.isNotEmpty &&
      boundaryPoints.length >= 3;
}
