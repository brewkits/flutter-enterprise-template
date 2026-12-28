import 'package:core_domain/core_domain.dart';
import 'package:flutter_base_core/services/validation_service.dart';
import 'package:feature_auth_api/domain/repositories/i_auth_repository.dart';
import 'package:feature_auth_api/src/models/user.dart';

/// Encapsulates the login business logic.
///
/// **Responsibilities:**
///   - Validate input before delegating to the repository.
///   - Map domain validation errors into typed exceptions — not HTTP codes.
///   - Keep [LoginCubit] thin (it just calls the use case and handles UI state).
///
/// **Usage:**
/// ```dart
/// final user = await LoginUseCase(repository).call(
///   email: 'user@example.com', password: 'P@ssw0rd',
/// );
/// ```
class LoginUseCase {
  const LoginUseCase(this._repository);

  final IAuthRepository _repository;

  Future<Result<User>> call({required String email, required String password}) async {
    // The same rules as the login form (ValidationService). Only presence
    // for the password: the new-password policy would lock out accounts
    // made under an older one.
    for (final check in [
      ValidationService.email(email),
      ValidationService.required(password, code: ApiCode.passwordRequired),
    ]) {
      if (!check.isValid) {
        return Result.failure(BusinessFailure(message: '', code: check.code));
      }
    }
    return _repository.loginAndGetProfile(
      email: email.trim(),
      password: password,
    );
  }
}
