import 'package:core_domain/domain/core_user.dart';
import 'package:flutter_base_core/infrastructure/media/media.dart';
import 'package:json_annotation/json_annotation.dart';

part 'user.g.dart';

@JsonSerializable()
class User {
  User({
    required this.id,
    this.name,
    this.firstName,
    this.lastName,
    this.email,
    this.phone,
    this.avatarPath,
    this.status,
    this.updatedAt,
    this.lastLoginAt,
    this.media,
  });

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);
  @JsonKey(name: 'id')
  final int id;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'first_name')
  final String? firstName;
  @JsonKey(name: 'last_name')
  final String? lastName;
  @JsonKey(name: 'email')
  final String? email;
  @JsonKey(name: 'phone')
  final String? phone;
  @JsonKey(name: 'avatar_path')
  final String? avatarPath;
  @JsonKey(name: 'status')
  final String? status;
  @JsonKey(name: 'updated_at')
  final String? updatedAt;
  @JsonKey(name: 'last_login_at')
  final String? lastLoginAt;
  @JsonKey(name: 'media')
  final Media? media;

  Map<String, dynamic> toJson() => _$UserToJson(this);

  /// Converts to [CoreUser] for use in core-level state (e.g. [AuthenticatedState]).
  ///
  /// Uses the most descriptive name available: full name → first name → last name.
  CoreUser toCoreUser() => CoreUser(
    id: id,
    name: name ?? [firstName, lastName].whereType<String>().join(' ').trim(),
    email: email,
    avatarPath: avatarPath,
  );
}
