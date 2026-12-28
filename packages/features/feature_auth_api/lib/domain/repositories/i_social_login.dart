import 'package:core_domain/core_domain.dart';
import 'package:feature_auth_api/src/models/user.dart';
import 'package:flutter/widgets.dart';

/// One way to sign in with an account the user already has elsewhere.
///
/// `flutter_base_social_login` has Google and Apple; an app can write its
/// own (LINE, Facebook...) and register it in [SocialSignInProviders].
abstract interface class SocialSignIn {
  /// What the backend calls it: `google`, `apple`.
  String get id;

  /// The brand, for the button: "Continue with [name]".
  String get name;

  /// The brand's logo for the button, as its guidelines want it.
  Widget logo(BuildContext context);

  /// Whether it works on this device. The button is hidden otherwise.
  Future<bool> isAvailable();

  /// Shows the provider's own sign-in. Null when the user closed it; throws
  /// when it failed.
  Future<SocialCredential?> authenticate();

  /// Forgets the chosen account, so the next [authenticate] asks again.
  Future<void> signOut();
}

/// What a provider answered. Only the backend can tell whether it is
/// genuine: nothing here may be used to decide who the user is.
class SocialCredential {
  const SocialCredential({
    required this.provider,
    required this.idToken,
    required this.nonce,
    this.authorizationCode,
    this.fullName,
  });

  /// [SocialSignIn.id].
  final String provider;

  /// The identity token the provider signed.
  final String idToken;

  /// The raw random value; the provider got only its SHA-256. A copied
  /// [idToken] is useless without it.
  final String nonce;

  /// Apple only: lets the backend end the sign-in at Apple when the account
  /// is deleted, which the App Store asks for.
  final String? authorizationCode;

  /// Apple only, and only the first time.
  final String? fullName;

  /// Without the secrets, for logs.
  @override
  String toString() => 'SocialCredential($provider)';
}

/// The providers the app offers, in the order of the buttons. Empty unless
/// an integration or the app registers its own.
class SocialSignInProviders {
  const SocialSignInProviders(this.all);

  final List<SocialSignIn> all;
}

/// Signing in through a [SocialSignIn]. See doc/architecture/social_login.md
/// for the backend contract.
abstract interface class ISocialLogin {
  /// The providers that work on this device.
  Future<List<SocialSignIn>> available();

  /// Opens a session with [credential] and returns the authed profile.
  Future<Result<User>> signIn(SocialCredential credential);
}
