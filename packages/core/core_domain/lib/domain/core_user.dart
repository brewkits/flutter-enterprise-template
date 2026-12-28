import 'package:equatable/equatable.dart';

/// Minimal user representation shared across the Core layer.
///
/// Feature packages (feature_auth, feature_settings…) may enrich this with
/// domain-specific fields via their own User models. When session state needs
/// to carry user identity (e.g. [AuthenticatedState]), always use [CoreUser]
/// so that Core stays free of feature-layer imports.
class CoreUser extends Equatable {
  const CoreUser({
    required this.id,
    required this.name,
    this.email,
    this.avatarPath,
  });

  factory CoreUser.fromJson(Map<String, dynamic> json) => CoreUser(
    id: json['id'] as int,
    name: json['name'] as String,
    email: json['email'] as String?,
    avatarPath: json['avatar_path'] as String?,
  );

  final int id;
  final String name;
  final String? email;
  final String? avatarPath;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'avatar_path': avatarPath,
  };

  @override
  List<Object?> get props => [id, name, email, avatarPath];

  /// Without the name and address: states are logged with their user.
  @override
  String toString() => 'CoreUser(id: $id)';
}
