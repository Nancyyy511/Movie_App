// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cast_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CastModel _$CastModelFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['name'],
    disallowNullValues: const ['name'],
  );
  return CastModel(
    name: json['name'] as String,
    characterName: json['character_name'] as String? ?? '',
    imageUrl: json['url_small_image'] as String?,
  );
}

Map<String, dynamic> _$CastModelToJson(CastModel instance) => <String, dynamic>{
  'name': instance.name,
  'character_name': instance.characterName,
  'url_small_image': instance.imageUrl,
};
