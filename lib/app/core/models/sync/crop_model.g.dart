// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'crop_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CropModel _$CropModelFromJson(Map<String, dynamic> json) => CropModel(
  serverId: json['id'] as String,
  hsCode: json['hsCode'] as String?,
  commonName: json['commonName'] as String,
);

Map<String, dynamic> _$CropModelToJson(CropModel instance) => <String, dynamic>{
  'id': instance.serverId,
  'hsCode': instance.hsCode,
  'commonName': instance.commonName,
};

CropSyncResponse _$CropSyncResponseFromJson(Map<String, dynamic> json) =>
    CropSyncResponse(
      success: json['success'] as bool? ?? false,
      message: json['message'] as String?,
      syncTime: json['syncTime'] as String?,
      totalCrops: (json['totalCrops'] as num?)?.toInt() ?? 0,
      crops:
          (json['crops'] as List<dynamic>?)
              ?.map((e) => CropModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
