// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'api_error.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ApiError _$ApiErrorFromJson(Map<String, dynamic> json) => ApiError(
  code: const ApiCodeConverter().fromJson(json['code'] as String?),
  message: json['message'] as String?,
  messageJa: json['message_ja'] as String?,
);

Map<String, dynamic> _$ApiErrorToJson(ApiError instance) => <String, dynamic>{
  'code': const ApiCodeConverter().toJson(instance.code),
  'message': instance.message,
  'message_ja': instance.messageJa,
};
