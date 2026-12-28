import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'envelope.dart';
import 'jwt.dart';

/// Who a checked identity token is about.
class Identity {
  const Identity(this.subject, this.email, {required this.emailVerified, this.name});

  /// The provider's id for the person. The only stable one: an email can
  /// change hands.
  final String subject;
  final String? email;
  final bool emailVerified;
  final String? name;
}

/// Google and Apple, as far as this backend sees them: tokens they signed.
/// [issue] is the provider's side (what a test, or a fake sign-in sheet,
/// uses); [verify] is the backend's. A real backend checks an RS256
/// signature against the provider's published keys instead of a shared
/// secret; everything else is the same.
class IdentityProviders {
  IdentityProviders({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  static const audience = 'mock-client-id';
  static const _issuers = {'google': 'https://accounts.google.com', 'apple': 'https://appleid.apple.com'};

  Jwt _keyOf(String provider) => Jwt('mock-$provider-signing-key');

  /// The token [provider] gives the app. [nonce] is what the app passed to
  /// the provider: the SHA-256 of the raw value it later sends the backend.
  String issue(
    String provider, {
    required String subject,
    required String nonce,
    String? email,
    bool emailVerified = true,
    String? name,
    String audience = IdentityProviders.audience,
    String? issuer,
    Duration lifetime = const Duration(hours: 1),
  }) => _keyOf(provider).sign({
    'iss': issuer ?? _issuers[provider],
    'aud': audience,
    'sub': subject,
    'exp': _clock().add(lifetime).millisecondsSinceEpoch ~/ 1000,
    'nonce': nonce,
    if (email != null) 'email': email,
    // Apple sends it as a string, Google as a boolean.
    'email_verified': provider == 'apple' ? '$emailVerified' : emailVerified,
    if (name != null) 'name': name,
  });

  /// Checks signature, issuer, audience, expiry and nonce. Every refusal has
  /// the same answer (`auth.008`).
  Identity verify(String provider, String idToken, String rawNonce) {
    final issuer = _issuers[provider];
    if (issuer == null) throw ApiFailure(400, Codes.badRequest, 'Unknown provider');
    final claims = _keyOf(provider).verify(idToken);
    final subject = claims?['sub'];
    final expires = claims?['exp'];
    if (claims == null ||
        claims['iss'] != issuer ||
        claims['aud'] != audience ||
        expires is! int ||
        expires <= _clock().millisecondsSinceEpoch ~/ 1000 ||
        claims['nonce'] != sha256.convert(utf8.encode(rawNonce)).toString() ||
        subject is! String) {
      throw ApiFailure(401, Codes.socialLoginRejected, 'Sign-in could not be confirmed');
    }
    return Identity(
      subject,
      claims['email'] as String?,
      emailVerified: '${claims['email_verified']}' == 'true',
      name: claims['name'] as String?,
    );
  }
}
