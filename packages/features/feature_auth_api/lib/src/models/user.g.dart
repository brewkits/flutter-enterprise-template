// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

User _$UserFromJson(Map<String, dynamic> json) => User(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String?,
  firstName: json['first_name'] as String?,
  lastName: json['last_name'] as String?,
  email: json['email'] as String?,
  phone: json['phone'] as String?,
  avatarPath: json['avatar_path'] as String?,
  status: json['status'] as String?,
  updatedAt: json['updated_at'] as String?,
  lastLoginAt: json['last_login_at'] as String?,
  media: json['media'] == null
      ? null
      : Media.fromJson(json['media'] as Map<String, dynamic>),
);

Map<String, dynamic> _$UserToJson(User instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'first_name': instance.firstName,
  'last_name': instance.lastName,
  'email': instance.email,
  'phone': instance.phone,
  'avatar_path': instance.avatarPath,
  'status': instance.status,
  'updated_at': instance.updatedAt,
  'last_login_at': instance.lastLoginAt,
  'media': instance.media,
};
