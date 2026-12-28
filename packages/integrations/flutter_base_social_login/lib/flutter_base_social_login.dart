/// Sign in with Google and Apple for flutter_base.
library;

import 'package:core_global_states/session_repository.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter_base_social_login/src/apple_social_sign_in.dart';
import 'package:flutter_base_social_login/src/google_social_sign_in.dart';
import 'package:get_it/get_it.dart';

export 'src/apple_social_sign_in.dart' show AppleSocialSignIn;
export 'src/google_social_sign_in.dart' show GoogleSocialSignIn;
export 'src/sign_in_nonce.dart' show SignInNonce;

/// Adds "Continue with Google" and "Continue with Apple" to the login page.
///
/// The backend decides who the user is: it checks the token each of them
/// signs (doc/architecture/social_login.md). Set up both providers first,
/// see this package's README: without the iOS URL scheme Google's SDK ends
/// the app when its button is tapped.
///
/// An app that offers [google] on iOS must offer an equal way that keeps the
/// user's email private (App Store guideline 4.8), which [apple] is.
class SocialLoginIntegration extends FlutterBaseIntegration {
  const SocialLoginIntegration({
    this.google,
    this.apple = const AppleSocialSignIn(),
    this.others = const [],
  });

  final GoogleSocialSignIn? google;
  final AppleSocialSignIn? apple;

  /// The app's own providers, after these two.
  final List<SocialSignIn> others;

  List<SocialSignIn> get _providers => [?apple, ?google, ...others];

  @override
  String get name => 'Social login';

  @override
  Future<void> initialize(IEnvironment environment) async {
    if (defaultTargetPlatform == TargetPlatform.iOS && google != null && apple == null) {
      Log.w(
        'Social login: the App Store asks for Sign in with Apple, or an equal, next to Google (4.8)',
      );
    }
  }

  @override
  Future<void> registerDependencies(GetIt di) async {
    di.registerLazySingleton<SocialSignInProviders>(
      () => SocialSignInProviders(_providers),
    );
  }

  /// The next person to sign in on this phone picks their own account.
  @override
  Future<void> onStarted(GetIt di) async {
    di<SessionRepository>().onSessionEnd(() async {
      for (final provider in _providers) {
        await provider.signOut();
      }
    });
  }
}
