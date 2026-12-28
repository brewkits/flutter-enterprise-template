// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'home_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_HomeModel _$HomeModelFromJson(Map<String, dynamic> json) => _HomeModel(
  greeting: json['greeting'] as String,
  unreadNotificationsCount: (json['unread_notifications_count'] as num).toInt(),
);

Map<String, dynamic> _$HomeModelToJson(_HomeModel instance) =>
    <String, dynamic>{
      'greeting': instance.greeting,
      'unread_notifications_count': instance.unreadNotificationsCount,
    };
