import 'package:core_domain/core_domain.dart';
import 'package:feature_auth_api/domain/repositories/i_user_repository.dart';
import 'package:feature_auth_api/src/models/user.dart';

/// Fetches the currently-authenticated user's profile.
///
/// Returns the cached value if available. Fetches from server otherwise.
/// Falls back to the locally-persisted snapshot if the server is unreachable.
class GetCurrentUserUseCase {
  const GetCurrentUserUseCase(this._repository);

  final IUserRepository _repository;

  Future<Result<User?>> call() => _repository.getCurrentUser();
}
