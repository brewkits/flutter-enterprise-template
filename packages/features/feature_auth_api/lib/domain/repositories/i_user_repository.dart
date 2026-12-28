import 'package:feature_auth_api/src/models/user.dart';
import 'package:feature_auth_api/domain/repositories/i_auth_repository.dart'
    show IAuthRepository;

import 'package:core_domain/core_domain.dart';

/// User-profile repository contract (ISP: profile operations only).
///
/// For authentication operations (login, logout, OTP, password reset)
/// see [IAuthRepository].
///
/// The concrete implementation lives in the data layer
/// (`feature_auth/data/repository/user_repository.dart`).
abstract class IUserRepository {
  /// Returns the currently-authenticated user, fetching remotely if not cached.
  ///
  /// Falls back to the locally-stored snapshot if the remote call fails.
  /// Returns `null` when no session exists.
  Future<Result<User?>> getCurrentUser();

  /// Returns the cached user snapshot without triggering a remote fetch.
  /// Returns `null` when no session exists.
  Future<Result<User?>> getLocalUser();

  /// Updates the authenticated user's profile fields.
  Future<Result<User>> updateProfile(
    int userId, {
    required Map<String, dynamic> fields,
  });

  /// Updates the authenticated user's profile fields offline, scheduling a sync.
  Future<Result<void>> updateProfileOffline(
    int userId, {
    required Map<String, dynamic> fields,
  });
}
