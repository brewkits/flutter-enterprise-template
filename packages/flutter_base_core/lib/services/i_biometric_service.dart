import 'dart:convert';

import 'package:equatable/equatable.dart';

/// Whose biometric login is stored on this device. Holds no secret.
class BiometricEnrollment extends Equatable {
  const BiometricEnrollment({required this.id, required this.accountId});

  /// Null when [encoded] is not something [encode] wrote.
  static BiometricEnrollment? decode(String? encoded) {
    if (encoded == null || encoded.isEmpty) return null;
    try {
      final json = jsonDecode(encoded);
      if (json case {'id': final String id, 'account': final String account}) {
        return BiometricEnrollment(id: id, accountId: account);
      }
    } on FormatException {
      // Fall through.
    }
    return null;
  }

  /// The server's id, used to turn the login off there.
  final String id;

  /// The account it signs in to, as `OutboxAccount.accountForUser` writes it.
  final String accountId;

  String encode() => jsonEncode({'id': id, 'account': accountId});

  @override
  List<Object?> get props => [id, accountId];
}

/// Biometric checks, and the token that signs the user in with them.
abstract class IBiometricService {
  /// Checks if the device supports biometrics and if any are enrolled.
  Future<bool> isAvailable();

  /// Triggers the system biometric prompt.
  /// [localizedReason] is shown to the user explaining why they need to authenticate.
  Future<bool> authenticate({required String localizedReason});

  /// The stored biometric login, or null. Shows no prompt.
  Future<BiometricEnrollment?> enrollment();

  /// Whether a biometric login is stored. Shows no prompt.
  Future<bool> hasToken();

  /// Stores [token] so that only a biometric check can read it. The user is
  /// asked to confirm; throws a `BiometricException` when they do not, with
  /// nothing stored.
  Future<void> saveToken(
    String token, {
    required BiometricEnrollment enrollment,
    String? localizedReason,
  });

  /// Asks for a biometric check and returns the token, or null when none is
  /// stored. Throws a `BiometricException` when the check does not pass;
  /// `BiometricEnrollmentChangedException` when the token is lost because a
  /// fingerprint or face was added or removed. The stored session, which it
  /// locked, is then cleared with it: the password is needed.
  Future<String?> loadToken({String? localizedReason});

  /// Removes the stored biometric login. Shows no prompt.
  Future<void> clearToken();
}
