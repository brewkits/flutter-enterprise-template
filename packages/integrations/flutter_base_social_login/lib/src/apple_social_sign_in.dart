import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_social_login/src/sign_in_nonce.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// Sign in with Apple on iOS. Not offered on Android, where Apple has only a
/// web page that needs a server of its own.
class AppleSocialSignIn implements SocialSignIn {
  const AppleSocialSignIn();

  @override
  String get id => 'apple';

  @override
  String get name => 'Apple';

  /// Apple allows its logo in black or white only.
  @override
  Widget logo(BuildContext context) => CustomPaint(
    painter: AppleLogoPainter(
      color: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black,
    ),
  );

  @override
  Future<bool> isAvailable() async =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS && await SignInWithApple.isAvailable();

  @override
  Future<SocialCredential?> authenticate() async {
    final nonce = SignInNonce();
    final AuthorizationCredentialAppleID answer;
    try {
      answer = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: nonce.hashed,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
    final idToken = answer.identityToken;
    if (idToken == null) throw StateError('Apple gave no identity token');
    final name = [
      answer.givenName,
      answer.familyName,
    ].nonNulls.join(' ').trim();
    return SocialCredential(
      provider: id,
      idToken: idToken,
      nonce: nonce.raw,
      authorizationCode: answer.authorizationCode,
      fullName: name.isEmpty ? null : name,
    );
  }

  /// Apple keeps no session in the app.
  @override
  Future<void> signOut() async {}
}
