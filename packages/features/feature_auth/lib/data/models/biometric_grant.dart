import 'package:json_annotation/json_annotation.dart';

part 'biometric_grant.g.dart';

/// The server's answer when biometric login is turned on.
@JsonSerializable(createToJson: false)
class BiometricGrant {
  const BiometricGrant({required this.enrollmentId, required this.token});

  factory BiometricGrant.fromJson(Map<String, dynamic> json) => _$BiometricGrantFromJson(json);

  @JsonKey(name: 'enrollment_id')
  final String enrollmentId;

  @JsonKey(name: 'biometric_token')
  final String token;
}
