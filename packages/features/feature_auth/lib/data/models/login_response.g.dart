// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'login_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LoginResponse _$LoginResponseFromJson(Map<String, dynamic> json) =>
    LoginResponse(
      id: (json['id'] as num).toInt(),
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
      userType: json['user_type'] == null
          ? UserType.customer
          : const UserTypeConverter().fromJson(json['user_type'] as String),
      signingKeyId: json['signing_key_id'] as String?,
      signingKey: json['signing_key'] as String?,
      signingKeyExpiresAt: json['signing_key_expires_at'],
    );

Map<String, dynamic> _$LoginResponseToJson(LoginResponse instance) =>
    <String, dynamic>{
      'id': instance.id,
      'access_token': instance.accessToken,
      'refresh_token': instance.refreshToken,
      'user_type': const UserTypeConverter().toJson(instance.userType),
      'signing_key_id': instance.signingKeyId,
      'signing_key': instance.signingKey,
      'signing_key_expires_at': instance.signingKeyExpiresAt,
    };
