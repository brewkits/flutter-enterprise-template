import 'package:core_domain/domain/session_signing_key.dart';
import 'package:core_network_api/converter/user_type_converter.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:json_annotation/json_annotation.dart';

part 'login_response.g.dart';

@JsonSerializable()
class LoginResponse {
  LoginResponse({
    required this.id,
    required this.accessToken,
    required this.refreshToken,
    this.userType = UserType.customer,
    this.signingKeyId,
    this.signingKey,
    this.signingKeyExpiresAt,
  });

  factory LoginResponse.fromJson(Map<String, dynamic> json) =>
      _$LoginResponseFromJson(json);
  final int id;

  @JsonKey(name: 'access_token')
  final String accessToken;

  @JsonKey(name: 'refresh_token')
  final String refreshToken;

  @JsonKey(name: 'user_type')
  @UserTypeConverter()
  UserType userType;

  /// Optional session request-signing key (doc/architecture/hmac_session_keys.md).
  @JsonKey(name: 'signing_key_id')
  final String? signingKeyId;

  @JsonKey(name: 'signing_key')
  final String? signingKey;

  /// Epoch seconds or ISO 8601, as the backend sends it.
  @JsonKey(name: 'signing_key_expires_at')
  final Object? signingKeyExpiresAt;

  /// The parsed signing key, or null when the backend sent none.
  SessionSigningKey? get sessionSigningKey =>
      SessionSigningKey.fromTokenPayload(<String, Object?>{
        'signing_key_id': signingKeyId,
        'signing_key': signingKey,
        'signing_key_expires_at': signingKeyExpiresAt,
      });

  NewSession toNewSession() => NewSession(
    userId: id,
    accessToken: accessToken,
    refreshToken: refreshToken,
    userType: userType,
    signingKey: sessionSigningKey,
  );

  Map<String, dynamic> toJson() => _$LoginResponseToJson(this);
}
