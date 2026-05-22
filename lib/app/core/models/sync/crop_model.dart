import 'package:json_annotation/json_annotation.dart';
part 'crop_model.g.dart';

/// Model for a crop synced from the server
@JsonSerializable()
class CropModel {
  @JsonKey(name: 'id')
  final String serverId;
  final String? hsCode;
  final String commonName;

  const CropModel({
    required this.serverId,
    this.hsCode,
    required this.commonName,
  });

  factory CropModel.fromJson(Map<String, dynamic> json) =>
      _$CropModelFromJson(json);
  Map<String, dynamic> toJson() => _$CropModelToJson(this);

  Map<String, dynamic> toDbMap() => {
    'server_id': serverId,
    'hs_code': hsCode,
    'common_name': commonName,
  };

  factory CropModel.fromDbMap(Map<String, dynamic> map) => CropModel(
    serverId: map['server_id'] as String,
    hsCode: map['hs_code'] as String?,
    commonName: map['common_name'] as String,
  );
}

/// API response for crops sync endpoint
@JsonSerializable(createToJson: false)
class CropSyncResponse {
  final bool success;
  final String? message;
  final String? syncTime;
  final int totalCrops;
  final List<CropModel> crops;

  const CropSyncResponse({
    this.success = false,
    this.message,
    this.syncTime,
    this.totalCrops = 0,
    this.crops = const [],
  });

  factory CropSyncResponse.fromJson(Map<String, dynamic> json) =>
      _$CropSyncResponseFromJson(json);
}
