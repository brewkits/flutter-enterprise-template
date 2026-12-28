import 'dart:convert';

import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:crypto/crypto.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_social_login/flutter_base_social_login.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:sign_in_with_apple_platform_interface/sign_in_with_apple_platform_interface.dart';

class _Google extends GoogleSignInPlatform with MockPlatformInterfaceMixin {
  final inits = <InitParameters>[];
  Exception? initFailure;
  GoogleSignInExceptionCode? failure;
  String? idToken = 'google-token';
  int signOuts = 0;

  @override
  Future<void> init(InitParameters params) async {
    inits.add(params);
    if (initFailure case final e?) throw e;
  }

  @override
  Stream<AuthenticationEvent>? get authenticationEvents => null;

  @override
  bool supportsAuthenticate() => true;

  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    if (failure case final code?) throw GoogleSignInException(code: code);
    return AuthenticationResults(
      user: const GoogleSignInUserData(email: 'a@example.com', id: '1'),
      authenticationTokens: AuthenticationTokenData(idToken: idToken),
    );
  }

  @override
  Future<void> signOut(SignOutParams params) async => signOuts++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Apple extends SignInWithApplePlatform with MockPlatformInterfaceMixin {
  AuthorizationErrorCode? failure;
  String? given = 'Mai';
  final nonces = <String?>[];

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<AuthorizationCredentialAppleID> getAppleIDCredential({
    required List<AppleIDAuthorizationScopes> scopes,
    WebAuthenticationOptions? webAuthenticationOptions,
    String? nonce,
    String? state,
  }) async {
    nonces.add(nonce);
    if (failure case final code?) throw SignInWithAppleAuthorizationException(code: code, message: '');
    return AuthorizationCredentialAppleID(
      userIdentifier: 'u',
      givenName: given,
      familyName: null,
      authorizationCode: 'code',
      email: null,
      identityToken: 'apple-token',
      state: null,
    );
  }
}

String _sha256(String s) => sha256.convert(utf8.encode(s)).toString();

void main() {
  late _Google google;
  late _Apple apple;

  setUp(() {
    GoogleSignInPlatform.instance = google = _Google();
    SignInWithApplePlatform.instance = apple = _Apple();
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test(
    'Google: initialized once, and the token is tied to the nonce sent along',
    () async {
      final signIn = GoogleSocialSignIn(
        serverClientId: 'server',
        iosClientId: 'ios',
      );
      final credential = (await signIn.authenticate())!;
      await signIn.authenticate();
      expect(google.inits, hasLength(1));
      expect(google.inits.single.serverClientId, 'server');
      expect(
        google.inits.single.clientId,
        isNull,
        reason: 'the iOS id means nothing on Android',
      );
      expect(google.inits.single.nonce, _sha256(credential.nonce));
      expect(credential.idToken, 'google-token');
      expect('$credential', isNot(contains('google-token')));
    },
  );

  test(
    'Google: closing it is not an error; a failure is, and can be tried again',
    () async {
      final signIn = GoogleSocialSignIn(serverClientId: 'server');
      google.failure = GoogleSignInExceptionCode.canceled;
      expect(await signIn.authenticate(), isNull);
      google.failure = GoogleSignInExceptionCode.providerConfigurationError;
      await expectLater(
        signIn.authenticate(),
        throwsA(isA<GoogleSignInException>()),
      );
      google
        ..failure = null
        ..idToken = null;
      await expectLater(signIn.authenticate(), throwsStateError);

      final other = GoogleSocialSignIn(serverClientId: 'server');
      google
        ..idToken = 'x'
        ..initFailure = Exception('no network');
      await expectLater(other.authenticate(), throwsException);
      google.initFailure = null;
      expect(await other.authenticate(), isNotNull);
    },
  );

  test(
    'Apple: a new nonce each time, the code for the backend, the name when it is given',
    () async {
      const signIn = AppleSocialSignIn();
      final first = (await signIn.authenticate())!;
      apple.given = null;
      final second = (await signIn.authenticate())!;
      expect(apple.nonces, [_sha256(first.nonce), _sha256(second.nonce)]);
      expect(first.nonce, isNot(second.nonce));
      expect(
        (first.authorizationCode, first.fullName, second.fullName),
        ('code', 'Mai', null),
      );

      apple.failure = AuthorizationErrorCode.canceled;
      expect(await signIn.authenticate(), isNull);
      apple.failure = AuthorizationErrorCode.failed;
      await expectLater(
        signIn.authenticate(),
        throwsA(isA<SignInWithAppleAuthorizationException>()),
      );
    },
  );

  test('each is offered only where it works', () async {
    final signIn = GoogleSocialSignIn(serverClientId: 'server');
    for (final (platform, withGoogle, withApple) in [
      (TargetPlatform.android, true, false),
      (TargetPlatform.iOS, true, true),
      (TargetPlatform.windows, false, false),
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      expect(await signIn.isAvailable(), withGoogle, reason: '$platform');
      expect(
        await const AppleSocialSignIn().isAvailable(),
        withApple,
        reason: '$platform',
      );
    }
  });

  test(
    'the integration replaces the empty list, and forgets the account when the session ends',
    () async {
      final di = GetIt.asNewInstance()..allowReassignment = true;
      final sessions = SessionRepository(TokenCache());
      di
        ..registerSingleton<SessionRepository>(sessions)
        ..registerSingleton(const SocialSignInProviders([]));
      final integration = SocialLoginIntegration(
        google: GoogleSocialSignIn(serverClientId: 'server'),
      );
      await integration.registerDependencies(di);
      await integration.onStarted(di);
      expect(di<SocialSignInProviders>().all.map((p) => p.id), [
        'apple',
        'google',
      ]);

      sessions.invalidate();
      await sessions.sessionEndSettled;
      expect(google.inits, isEmpty, reason: 'Google was never used');
      await di<SocialSignInProviders>().all.last.authenticate();
      sessions.invalidate();
      await sessions.sessionEndSettled;
      expect(google.signOuts, 1);
    },
  );

  testWidgets('the logos draw', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Column(
            children: [
              for (final p in [
                const AppleSocialSignIn(),
                GoogleSocialSignIn(serverClientId: ''),
              ])
                SizedBox.square(dimension: 20, child: p.logo(context)),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
