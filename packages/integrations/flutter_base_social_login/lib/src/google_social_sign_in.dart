import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_social_login/src/sign_in_nonce.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Sign in with Google on Android and iOS.
class GoogleSocialSignIn implements SocialSignIn {
  GoogleSocialSignIn({required this.serverClientId, this.iosClientId});

  /// The OAuth client id of type "Web application": the audience the
  /// backend checks in the token.
  final String serverClientId;

  /// The OAuth client id of type "iOS". Not needed when `GIDClientID` is in
  /// `Info.plist`.
  final String? iosClientId;

  /// The plugin takes a nonce only when it is initialized, once per run of
  /// the app, so every sign-in of the run shares this one. A failed
  /// initialize is tried again.
  final _nonce = SignInNonce();
  Future<void>? _ready;

  Future<void> _initialize() async {
    final ready = _ready ??= GoogleSignIn.instance.initialize(
      clientId: defaultTargetPlatform == TargetPlatform.iOS ? iosClientId : null,
      serverClientId: serverClientId,
      nonce: _nonce.hashed,
    );
    try {
      await ready;
    } on Object {
      _ready = null;
      rethrow;
    }
  }

  @override
  String get id => 'google';

  @override
  String get name => 'Google';

  @override
  Widget logo(BuildContext context) => SvgPicture.string(_logo);

  @override
  Future<bool> isAvailable() async =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS) &&
      GoogleSignIn.instance.supportsAuthenticate();

  @override
  Future<SocialCredential?> authenticate() async {
    await _initialize();
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) throw StateError('Google gave no identity token: check serverClientId');
    return SocialCredential(provider: id, idToken: idToken, nonce: _nonce.raw);
  }

  @override
  Future<void> signOut() async {
    // Never used in this run: nothing to forget, and no reason to wake
    // Google's SDK up.
    if (_ready == null) return;
    await _initialize();
    await GoogleSignIn.instance.signOut();
  }

  /// Google's "G", in the colours its branding guidelines ask for.
  static const _logo = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
<path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/>
<path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/>
<path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/>
<path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/>
</svg>''';
}
