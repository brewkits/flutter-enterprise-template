// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'media.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Media _$MediaFromJson(Map<String, dynamic> json) => Media(
  id: (json['id'] as num?)?.toInt(),
  url: json['url'] as String?,
  s3Path: json['s3_path'] as String?,
  purpose: json['purpose'] as String?,
  updatedAt: _$JsonConverterFromJson<String, DateTime>(
    json['updated_at'],
    const DateTimeConverter().fromJson,
  ),
);

Map<String, dynamic> _$MediaToJson(Media instance) => <String, dynamic>{
  'id': instance.id,
  'url': instance.url,
  's3_path': instance.s3Path,
  'purpose': instance.purpose,
  'updated_at': _$JsonConverterToJson<String, DateTime>(
    instance.updatedAt,
    const DateTimeConverter().toJson,
  ),
};

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);
