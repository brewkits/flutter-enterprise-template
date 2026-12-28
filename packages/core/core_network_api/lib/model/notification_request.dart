import 'package:json_annotation/json_annotation.dart';

part 'notification_request.g.dart';

@JsonSerializable()
class RegisterDeviceRequest {
  RegisterDeviceRequest({
    required this.userId,
    required this.fcmToken,
    this.platform = 'ios',
  });

  factory RegisterDeviceRequest.create({
    required String userId,
    required String fcmToken,
  }) => RegisterDeviceRequest(userId: userId, fcmToken: fcmToken);

  factory RegisterDeviceRequest.fromJson(Map<String, dynamic> json) =>
      _$RegisterDeviceRequestFromJson(json);
  @JsonKey(name: 'user_id')
  final String userId;
  @JsonKey(name: 'fcm_token')
  final String fcmToken;
  @JsonKey(name: 'platform')
  final String platform;

  Map<String, dynamic> toJson() => _$RegisterDeviceRequestToJson(this);
}

@JsonSerializable()
class FcmTokenResponse {
  FcmTokenResponse({required this.id});

  factory FcmTokenResponse.fromJson(Map<String, dynamic> json) =>
      _$FcmTokenResponseFromJson(json);
  final int id;

  Map<String, dynamic> toJson() => _$FcmTokenResponseToJson(this);
}
