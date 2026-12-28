import 'package:json_annotation/json_annotation.dart';

part 'fcm_token_response.g.dart';

/// Response model for FCM token registration
/// API spec: POST /v1/fcm_tokens
/// Response: {data: {id: number, user_id: number}}
@JsonSerializable()
class FcmTokenResponse {
  const FcmTokenResponse({
    required this.id,
    required this.userId,
  });

  factory FcmTokenResponse.fromJson(Map<String, dynamic> json) =>
      _$FcmTokenResponseFromJson(json);
  final int id;

  @JsonKey(name: 'user_id')
  final int userId;

  Map<String, dynamic> toJson() => _$FcmTokenResponseToJson(this);
}
