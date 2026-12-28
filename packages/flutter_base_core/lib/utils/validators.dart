import 'package:flutter_base_core/services/validation_service.dart';

/// Yes/no shortcuts over [ValidationService], which holds the rules (and
/// the codes to show the user). Kept for existing callers.
class Validators {
  static bool isEmailValid(String? email) => ValidationService.email(email).isValid;

  /// The policy for a new password; see [ValidationService.password].
  static bool isPasswordValid(String? password) =>
      ValidationService.password(password).isValid;
}
