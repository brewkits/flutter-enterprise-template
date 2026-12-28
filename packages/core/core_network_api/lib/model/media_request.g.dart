// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'media_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DownloadUrlRequest _$DownloadUrlRequestFromJson(Map<String, dynamic> json) =>
    DownloadUrlRequest(id: (json['id'] as num).toInt());

Map<String, dynamic> _$DownloadUrlRequestToJson(DownloadUrlRequest instance) =>
    <String, dynamic>{'id': instance.id};

PresignedUrlRequest _$PresignedUrlRequestFromJson(Map<String, dynamic> json) =>
    PresignedUrlRequest(
      items: (json['items'] as List<dynamic>)
          .map((e) => PresignedUrlItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$PresignedUrlRequestToJson(
  PresignedUrlRequest instance,
) => <String, dynamic>{'items': instance.items};

PresignedUrlItem _$PresignedUrlItemFromJson(Map<String, dynamic> json) =>
    PresignedUrlItem(
      filename: json['filename'] as String,
      purpose: json['purpose'] as String?,
    );

Map<String, dynamic> _$PresignedUrlItemToJson(PresignedUrlItem instance) =>
    <String, dynamic>{
      'filename': instance.filename,
      'purpose': instance.purpose,
    };
