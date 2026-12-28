import 'package:core_domain/constants/enum/user_type.dart';
import 'package:core_domain/core_domain.dart';
export 'package:core_domain/constants/enum/user_type.dart' show UserType;
import 'package:feature_auth_api/src/models/user.dart';

/// What a backend answers to a sign-in, however the user proved who they are.
class NewSession {
  const NewSession({
    required this.userId,
    required this.accessToken,
    required this.refreshToken,
    this.userType = UserType.customer,
    this.signingKey,
    this.user,
  });

  /// The account's id. Writes made offline are queued under it, so it must
  /// be the same at every sign-in of the same person.
  final int userId;
  final String accessToken;
  final String refreshToken;
  final UserType userType;

  /// The key that signs this session's requests, from a backend that issues
  /// one (doc/architecture/hmac_session_keys.md).
  final SessionSigningKey? signingKey;

  /// The profile, when the sign-in already returned it. Without it the base
  /// asks its own profile endpoint.
  final User? user;

  /// Without the secrets, for logs.
  @override
  String toString() => 'NewSession(user $userId)';
}

/// Signs the user in with a session the app got from its own backend call: a
/// phone number and a code, single sign-on, a sign-up that ends signed in.
///
/// For an app with its own sign-in page (`AppExtensions.authRoutes`) or its
/// own sign-up page. It does everything the base's sign-in does afterwards:
/// stores the tokens, gives queued writes back to their account, removes
/// another person's biometric login, opens the app, registers the phone for
/// notifications.
///
/// ```dart
/// final answer = await myBackend.confirmCode(phone, code);
/// final result = await di<ISessionStarter>().start(
///   NewSession(userId: answer.id, accessToken: answer.access, refreshToken: answer.refresh),
/// );
/// result.when(success: (_) {}, failure: showFailure); // success: the router moves on
/// ```
abstract interface class ISessionStarter {
  /// On failure nothing of [session] stays on the device.
  Future<Result<User>> start(NewSession session);
}
