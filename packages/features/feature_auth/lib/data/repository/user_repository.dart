import 'dart:async';
import 'dart:convert';

import 'package:feature_auth/data/biometric_login.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_base_core/storage/database/app_database.dart' hide User;
import 'package:flutter_base_core/network/outbox_account.dart';
import 'package:flutter_base_core/storage/database/daos/outbox_dao.dart';
import 'package:feature_auth/data/models/login_request.dart';
import 'package:feature_auth/data/models/login_response.dart';
import 'package:feature_auth/data/remote/user_remote_data_source.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart'
    show DeviceRepository;
import 'package:core_network_api/base_repository.dart';
import 'package:core_storage_api/local_storage.dart' show LocalStorage;
import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';

import 'package:core_domain/core_domain.dart';

abstract class UserRepository {
  Future<Result<void>> setUserAccessToken(String accessToken);

  Future<Result<String?>> getUserAccessToken();

  Future<Result<LoginResponse>> login(LoginRequest request);

  /// Authenticates with [email]/[password] and returns the authed profile.
  Future<Result<User>> loginAndGetProfile({
    required String email,
    required String password,
  });

  /// Authenticates with a biometric [token] and returns the authed profile.
  Future<Result<User>> loginWithBiometricToken(String token);

  Future<Result<User>> getProfile(int id);

  Future<Result<User?>> getCurrentUser();

  Future<Result<User?>> getLocalUser();

  Future<Result<User>> updateProfile(
    int userId, {
    required Map<String, dynamic> fields,
  });

  Future<Result<void>> getConfirmationCodeByEmail(String email);

  Future<Result<void>> verifyConfirmationCode(String email, String otp);

  Future<Result<void>> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  });

  /// Clears locally stored auth tokens and user data.
  ///
  /// Device-token unregistration is handled by [LogoutUseCase], which
  /// injects [DeviceRepository] directly — keeping infra concerns out of
  /// the data-layer repository.
  Future<Result<void>> logout();
}

/// [UserRepositoryImpl] implements three interfaces to adhere to the Interface
/// Segregation Principle (ISP):
/// - [UserRepository]  — full data-layer contract (legacy consumers)
/// - [IAuthRepository] — ISP: auth operations only (LoginCubit, LogoutUseCase)
/// - [IUserRepository] — ISP: profile operations only (SplashCubit, ProfileCubit)
///
/// **Design Guardrail:**
/// Do not downcast injected [IUserRepository] or [IAuthRepository] instances back to
/// [UserRepositoryImpl] or other sibling contracts, as this bypasses compilation safeguards,
/// couples presentation modules to concrete data-layer details, and violates ISP.
@lazySingleton
class UserRepositoryImpl extends BaseRepository
    implements UserRepository, IAuthRepository, IUserRepository {
  UserRepositoryImpl(
    this._storage,
    this._userRemoteDataSource,
    this._db,
    this._outboxDao,
    this._tokenCache, {
    OutboxAccount? outboxAccount,
    SessionRepository? sessionRepository,
    IBiometricService? biometrics,
  }) : _biometrics = biometrics,
       _outboxAccount = outboxAccount ?? OutboxAccount(_storage, _tokenCache),
       _sessionRepository = sessionRepository;

  /// The biometric login stored on this device, if the app has one.
  final IBiometricService? _biometrics;

  /// Ends the session app-wide after a logout or an account deletion: the
  /// router goes to the login screen, and every cleanup registered with
  /// [SessionRepository.onSessionEnd] runs, features' own included.
  final SessionRepository? _sessionRepository;

  /// Stamps the rows this repository queues with the signed-in account.
  final OutboxAccount _outboxAccount;

  /// In-memory user cache.
  ///
  /// A plain nullable field rather than [ValueNotifier] because this is a
  /// stateless data-layer concern. UI state belongs in [AuthenticationCubit];
  /// reactive widgets should subscribe to that Cubit, not to a Notifier
  /// exposed by a repository.
  User? _currentUser;

  final LocalStorage _storage;
  final UserRemoteDataSource _userRemoteDataSource;
  final LocalDatabase _db;
  final OutboxDao _outboxDao;

  /// In-memory copy of the access token that HeaderInterceptor attaches.
  /// It must follow every login and logout: it is only reloaded from storage
  /// while empty, so a stale value would keep sending the previous account's
  /// token after a new login.
  final TokenCache _tokenCache;

  @override
  Future<Result<void>> setUserAccessToken(String accessToken) async =>
      executeApi(() async {
        await _storage.write(StorageKey.userAccessToken, accessToken);
        _tokenCache.set(accessToken);
      });

  @override
  Future<Result<String?>> getUserAccessToken() async =>
      executeApi(() => _storage.read<String>(StorageKey.userAccessToken));

  @override
  Future<Result<LoginResponse>> login(LoginRequest request) async {
    return executeApi(() => _userRemoteDataSource.login(request));
  }

  @override
  Future<Result<User>> loginAndGetProfile({
    required String email,
    required String password,
  }) async {
    return executeApi(() async {
      final loginResponse = await _userRemoteDataSource.login(
        LoginRequest(email: email, password: password),
      );
      return _openSession(loginResponse.toNewSession());
    });
  }

  /// Opens a session the app got by itself. For [SessionStarter](../session_starter.dart).
  Future<Result<User>> openSession(NewSession session) => executeApi(() => _openSession(session));

  Future<User> _openSession(NewSession session) async {
    // Everything below starts the new session. If any of it fails (the
    // profile call above all), undo it: a failed login must not leave a
    // cached token the outbox worker would use, or stored tokens.
    try {
      await _storage.write(StorageKey.userAccessToken, session.accessToken);
      await _storage.write(
        StorageKey.userRefreshToken,
        session.refreshToken,
      );
      // The new session's signing key replaces any earlier one; a backend
      // that issues none leaves requests on the app-key signature.
      final signingKey = session.signingKey;
      if (signingKey != null) {
        await _storage.write(StorageKey.sessionSigningKey, signingKey.encode());
      } else {
        await _storage.delete(StorageKey.sessionSigningKey);
      }
      // Rows this account queued before its last session ended are sent
      // again; another account's rows stay held. Before the token goes into
      // the cache, so the outbox worker never sees this token paired with
      // the previous account.
      await _storage.write(
        StorageKey.outboxAccount,
        OutboxAccount.accountForUser(session.userId),
      );
      // Before the profile call below, so it already carries this account's
      // token rather than one cached from a previous session.
      _tokenCache
        ..set(session.accessToken)
        ..setSigningKey(signingKey);
      await _storage.write(StorageKey.userType, session.userType.name);
      final user = session.user ?? await _userRemoteDataSource.getProfile(session.userId);
      _currentUser = user;
      await _storage.write(StorageKey.userInfo, jsonEncode(user.toJson()));
      await _dropBiometricsOfOthers(session.userId);
      return user;
    } on Object {
      _tokenCache.invalidate();
      _currentUser = null;
      await _storage.clearSession();
      // The server did open a session: end it there too (best effort).
      unawaited(_endSessionOnServer(session.refreshToken));
      rethrow;
    }
  }

  /// One biometric login per device: when somebody else signs in, the
  /// previous account's must neither lock their session nor stay usable.
  Future<void> _dropBiometricsOfOthers(int userId) async {
    try {
      final enrollment = await _biometrics?.enrollment();
      if (enrollment == null || enrollment.accountId == OutboxAccount.accountForUser(userId)) return;
      await _biometrics?.clearToken();
      unawaited(BiometricLogin.revokeOnServer(_userRemoteDataSource, enrollment.id));
    } on Object catch (e) {
      // Not a reason to refuse a login that worked.
      Log.e('UserRepository: could not clear the previous biometric login', error: e);
    }
  }

  @override
  Future<Result<User>> loginWithBiometricToken(String token) async {
    final response = await executeApi(() => _userRemoteDataSource.loginWithBiometricToken(token));
    return response.when(
      success: (data) => executeApi(() => _openSession(data.toNewSession())),
      failure: (failure) async {
        final refused = failure is AuthFailure || (failure is ServerFailure && failure.statusCode == '401');
        if (!refused) return Result.failure(failure);
        try {
          // A session still stored here was locked behind this token; without
          // it the next start would open that session unchecked.
          await _storage.clearSession();
          await _biometrics?.clearToken();
        } on Object catch (e) {
          Log.e('UserRepository: could not clear the refused biometric login', error: e);
        }
        return Result.failure(
          ServerFailure(
            message: '',
            code: ApiCode.biometricNotSetUp,
            statusCode: '401',
            originalError: failure.originalError,
          ),
        );
      },
    );
  }

  /// Signs in with what Google or Apple answered, and returns the authed
  /// profile. For [SocialLogin](../social_login.dart).
  Future<Result<User>> loginWithSocialCredential(SocialCredential credential) => executeApi(
    () async => _openSession((await _userRemoteDataSource.loginWithSocialCredential(credential)).toNewSession()),
  );

  @override
  Future<Result<User?>> getCurrentUser() async {
    return executeApi(() async {
      if (_currentUser == null) {
        final localUserResult = await getLocalUser();
        final localUser = localUserResult.when(success: (data) => data, failure: (_) => null);
        if (localUser != null) {
          try {
            final remoteUser = await _userRemoteDataSource.getProfile(localUser.id);
            await _storage.write(
              StorageKey.userInfo,
              jsonEncode(remoteUser.toJson()),
            );
            _currentUser = remoteUser;
          } on Object catch (_) {
            _currentUser = localUser;
          }
        }
      }

      return _currentUser;
    });
  }

  @override
  Future<Result<User?>> getLocalUser() async {
    return executeApi(() async {
      final userJson = await _storage.read<String>(StorageKey.userInfo);
      if (userJson == null) return null;
      try {
        return User.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
      } on Object catch (e) {
        // Corrupted or incompatible cached JSON (e.g. after a model migration).
        // Wipe the stale data so the next call fetches fresh from the API.
        Log.e('getLocalUser: corrupted user cache — clearing', error: e);
        await _storage.write(StorageKey.userInfo, null);
        return null;
      }
    });
  }

  @override
  Future<Result<User>> getProfile(int id) {
    return executeApi(() => _userRemoteDataSource.getProfile(id));
  }

  @override
  Future<Result<User>> updateProfile(
    int userId, {
    required Map<String, dynamic> fields,
  }) async {
    return executeApi(() async {
      final updatedUser = await _userRemoteDataSource.updateProfile(
        userId,
        fields,
      );

      await _storage.write(StorageKey.userInfo, jsonEncode(updatedUser.toJson()));
      _currentUser = updatedUser;

      return updatedUser;
    });
  }

  @override
  Future<Result<void>> updateProfileOffline(
    int userId, {
    required Map<String, dynamic> fields,
  }) async {
    return executeApi(() async {
      // Queued for the signed-in account only (see OutboxAccount).
      final account = await _outboxAccount.active();
      if (account == null) {
        throw StateError('updateProfileOffline: no active session');
      }
      // 1. Perform database transaction first to ensure it succeeds.
      await _db.transaction(() async {
        await _outboxDao.insertItem(
          OutboxItemsCompanion(
            path: Value('/v1/users/$userId'),
            method: const Value('PUT'),
            payload: Value(jsonEncode(fields)),
            status: const Value('pending'),
            idempotencyKey: Value(const Uuid().v4()),
            accountId: Value(account),
          ),
        );
      });

      // 2. Perform external cache writes only after the transaction successfully completes.
      if (_currentUser != null) {
        final updatedUserMap = _currentUser!.toJson()..addAll(fields);
        final updatedUser = User.fromJson(updatedUserMap);
        await _storage.write(
          StorageKey.userInfo,
          jsonEncode(updatedUser.toJson()),
        );
        _currentUser = updatedUser;
      }
    });
  }

  @override
  Future<Result<void>> getConfirmationCodeByEmail(String email) {
    return executeApi(() => _userRemoteDataSource.getConfirmationCodeByEmail(email));
  }

  // IAuthRepository clean-name delegates
  @override
  Future<Result<void>> sendConfirmationCode(String email) =>
      getConfirmationCodeByEmail(email);

  @override
  Future<Result<void>> verifyOtp({required String email, required String otpCode}) =>
      verifyConfirmationCode(email, otpCode);

  @override
  Future<Result<void>> verifyConfirmationCode(String email, String otp) {
    return executeApi(() => _userRemoteDataSource.verifyConfirmationCode(email, otp));
  }

  @override
  Future<Result<void>> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    return executeApi(() async {
      await _userRemoteDataSource.resetPassword(
        email: email,
        otp: otp,
        newPassword: newPassword,
      );
      await logout();
    });
  }

  @override
  Future<Result<void>> deleteAccount() async {
    return executeApi(() async {
      // Server first: if it fails, nothing local is touched and the user can
      // try again while still signed in.
      await _userRemoteDataSource.deleteAccount();
      _tokenCache.invalidate();
      _currentUser = null;
      // The account is gone on the server: the session ends app-wide even if
      // clearing something here fails (the error is still reported).
      try {
        await _storage.clearSession();
        // Data tied to this person, beyond the session: the stored biometric
        // login and the Settings memo. Device preferences (theme, language,
        // consent) stay; they belong to whoever holds the phone.
        await _biometrics?.clearToken();
        await _storage.delete(StorageKey.secureMemo);
        await _db.clearAllTables();
      } finally {
        _sessionRepository?.invalidate();
      }
    });
  }

  @override
  Future<Result<void>> logout() async {
    return executeApi(() async {
      // clearSession() deletes only auth tokens, userInfo, and userType.
      // It preserves themeApp, languageApp, fcmToken, and uniqueDeviceKey so
      // the user's preferences and push registration survive across logouts.
      // Drop the in-memory token first: even if clearing storage fails, no
      // later request may go out with this account's token.
      // Read before the session is cleared: the refresh token revokes the
      // session on the server below.
      String? refreshToken;
      try {
        refreshToken = await _storage.read<String>(StorageKey.userRefreshToken);
      } on Object catch (e) {
        Log.w('UserRepository: refresh token unavailable at logout: $e');
      }
      // Whose session this is, read while it is still active.
      String? account;
      try {
        account = await _outboxAccount.active();
      } on Object catch (e) {
        Log.w('UserRepository: outbox account unavailable at logout: $e');
      }
      _tokenCache.invalidate();
      _currentUser = null;
      // From here the session is over whatever fails: the server is still
      // told, and the app still signs out (the error is still reported).
      try {
        // Writes not synced yet stay queued for this account and go out when
        // it signs in again (see OutboxAccount); rows from before accounts
        // were recorded are given to it, so another account never sends them.
        if (account != null) await _outboxDao.assignUnowned(account);
        await _storage.clearSession();
        await _db.clearSessionData();
      } finally {
        // The device forgets the session whether or not the server answers;
        // revoking it there as well means a copied refresh token stops working.
        if (refreshToken != null) unawaited(_endSessionOnServer(refreshToken));
        _sessionRepository?.invalidate();
      }
    });
  }

  Future<void> _endSessionOnServer(String refreshToken) async {
    try {
      await _userRemoteDataSource
          .logout(refreshToken)
          .timeout(const Duration(seconds: 10));
    } on Object catch (e) {
      // Offline, or a backend without the endpoint: the token still expires.
      Log.w('UserRepository: server logout failed: $e');
    }
  }
}
