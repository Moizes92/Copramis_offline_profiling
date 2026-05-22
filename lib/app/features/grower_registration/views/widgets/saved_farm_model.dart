/// Saved Farm Model
/// Model for saved farm data
library;

import 'crops_selection_field.dart';
import 'farm_boundary_card.dart';

/// Farm model for saved farms
class SavedFarm {
  final String? farmId;
  final double totalFarmSize;
  final String sizeUnit;
  final double cultivatedArea;
  final String landOwnership;
  final String currentLandUse;
  final String soilType;
  final String farmingType;
  final bool soilTested;
  final String? attachmentFileName;
  final String? attachmentBase64;
  final String? attachmentType;
  final List<Crop> crops;
  final List<BoundaryPoint> boundary;
  final String? wardId;
  final String? villageId;

  const SavedFarm({
    this.farmId,
    required this.totalFarmSize,
    required this.sizeUnit,
    required this.cultivatedArea,
    required this.landOwnership,
    required this.currentLandUse,
    required this.soilType,
    required this.farmingType,
    required this.soilTested,
    this.attachmentFileName,
    this.attachmentBase64,
    this.attachmentType,
    this.crops = const [],
    this.boundary = const [],
    this.wardId,
    this.villageId,
  });

  SavedFarm copyWith({
    String? farmId,
    double? totalFarmSize,
    String? sizeUnit,
    double? cultivatedArea,
    String? landOwnership,
    String? currentLandUse,
    String? soilType,
    String? farmingType,
    bool? soilTested,
    String? attachmentFileName,
    String? attachmentBase64,
    String? attachmentType,
    List<Crop>? crops,
    List<BoundaryPoint>? boundary,
    String? wardId,
    String? villageId,
  }) {
    return SavedFarm(
      farmId: farmId ?? this.farmId,
      totalFarmSize: totalFarmSize ?? this.totalFarmSize,
      sizeUnit: sizeUnit ?? this.sizeUnit,
      cultivatedArea: cultivatedArea ?? this.cultivatedArea,
      landOwnership: landOwnership ?? this.landOwnership,
      currentLandUse: currentLandUse ?? this.currentLandUse,
      soilType: soilType ?? this.soilType,
      farmingType: farmingType ?? this.farmingType,
      soilTested: soilTested ?? this.soilTested,
      attachmentFileName: attachmentFileName ?? this.attachmentFileName,
      attachmentBase64: attachmentBase64 ?? this.attachmentBase64,
      attachmentType: attachmentType ?? this.attachmentType,
      crops: crops ?? this.crops,
      boundary: boundary ?? this.boundary,
      wardId: wardId ?? this.wardId,
      villageId: villageId ?? this.villageId,
    );
  }
}
