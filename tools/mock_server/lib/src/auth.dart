import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'config.dart';
import 'envelope.dart';
import 'identity.dart';
import 'jwt.dart';

class MockUser {
  const MockUser(this.id, this.email, this.password, this.name, {this.emailConfirmed = true});

  final int id;
  final String email;

  /// Null for an account that only signs in with Google or Apple.
  final String? password;
  final String name;

  /// Whether this backend itself checked that the email is the user's.
  final bool emailConfirmed;
}

class _RefreshEntry {
  _RefreshEntry(this.userId, this.family);

  final int userId;
  final int family;
  bool used = false;
  DateTime? usedAt;

  /// The token this one was exchanged for.
  String? successor;
}

class TokenPair {
  TokenPair(this.accessToken, this.refreshToken, [this.signingKey]);

  final String accessToken;
  final String refreshToken;
  final SigningKey? signingKey;

  /// Token fields of a login or refresh response.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'access_token': accessToken,
    'refresh_token': refreshToken,
    if (signingKey != null) ...signingKey!.toJson(),
  };
}

/// A per-session request-signing key (HMAC v2).
class SigningKey {
  SigningKey(this.id, this.secret, this.userId, this.family, this.expiresAt);

  final String id;
  final List<int> secret;
  final int userId;
  final int family;
  final DateTime expiresAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'signing_key_id': id,
    'signing_key': base64Url.encode(secret).replaceAll('=', ''),
    'signing_key_expires_at': expiresAt.millisecondsSinceEpoch ~/ 1000,
  };
}

/// The caller behind a valid bearer token.
class AuthSession {
  const AuthSession(this.userId, this.family);

  final int userId;
  final int family;
}

/// A device's biometric login. Only a hash of its token is kept, as a real
/// backend should: a leaked table then opens no account.
class _BiometricEnrollment {
  _BiometricEnrollment(this.userId, this.tokenHash, this.expiresAt);

  final int userId;
  final String tokenHash;
  final DateTime expiresAt;
}

/// What the device gets when biometric login is turned on. [token] is sent
/// once and never again.
class BiometricGrant {
  const BiometricGrant(this.enrollmentId, this.token, this.expiresAt);

  final String enrollmentId;
  final String token;
  final DateTime expiresAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'enrollment_id': enrollmentId,
    'biometric_token': token,
    'expires_at': expiresAt.toIso8601String(),
  };
}

/// Users, JWT access tokens and single-use rotating refresh tokens.
class AuthService {
  AuthService(this._config, {DateTime Function()? clock})
    : _jwt = Jwt(_config.jwtSecret),
      _clock = clock ?? DateTime.now;

  /// The server's clock: what it issues and checks runs on the time it sends
  /// in `Date`, also when that is skewed.
  final DateTime Function() _clock;

  final ServerConfig _config;
  final Jwt _jwt;

  static const List<MockUser> users = <MockUser>[
    MockUser(1, 'alice@example.com', 'password123', 'Alice Nguyen'),
    MockUser(2, 'bob@example.com', 'password123', 'Bob Tanaka'),
  ];

  /// Accounts made by signing in with Google or Apple.
  final List<MockUser> _signedUp = <MockUser>[];

  /// `<provider>:<subject>` to user id.
  final Map<String, int> _socialAccounts = <String, int>{};

  /// Apple's authorization code per user, kept (as the refresh token a real
  /// backend swaps it for) to end the sign-in at Apple when the account is
  /// deleted.
  final Map<int, String> _appleCodes = <int, String>{};

  /// Codes given back to Apple on account deletion.
  final List<String> revokedAtApple = <String>[];

  /// Every account that exists.
  Iterable<MockUser> get allUsers => users.followedBy(_signedUp);

  final Map<String, _RefreshEntry> _refresh = <String, _RefreshEntry>{};
  final Map<String, SigningKey> _signingKeys = <String, SigningKey>{};
  final Random _random = Random.secure();
  int _keySeq = 0;
  final Map<String, _BiometricEnrollment> _biometric = <String, _BiometricEnrollment>{};
  final Set<int> _revokedFamilies = <int>{};

  /// Users whose account was deleted: they can no longer sign in, and their
  /// tokens stop working at once.
  final Set<int> deletedUsers = <int>{};
  int _seq = 0;
  int _familySeq = 0;

  /// Bumped by chaos "expire tokens": every access token issued earlier is
  /// rejected, simulating server-side expiry/revocation mid-session.
  int epoch = 0;

  int refreshCalls = 0;
  int loginCalls = 0;

  MockUser? findUser(int id) {
    for (final u in allUsers) {
      if (u.id == id) return u;
    }
    return null;
  }

  TokenPair login(String email, String password) {
    loginCalls++;
    for (final u in allUsers) {
      if (u.email == email && u.password == password && !deletedUsers.contains(u.id)) {
        return _issue(u.id, ++_familySeq);
      }
    }
    throw ApiFailure(401, 'auth.001', 'Invalid credentials');
  }

  /// A new account with a password, signed in at once. Its email is not
  /// confirmed: this mock sends no mail.
  (int, TokenPair) register(String name, String email, String password) {
    if (_accountOf(email) != null) throw ApiFailure(409, Codes.emailTaken, 'This email has an account');
    final id = 100 + _signedUp.length;
    _signedUp.add(MockUser(id, email, password, name, emailConfirmed: false));
    return (id, _issue(id, ++_familySeq));
  }

  /// The code every "mail" of this mock contains.
  static const String emailCode = '123456';
  final Set<String> _codesSent = <String>{};

  void sendCode(String email) => _codesSent.add(email.toLowerCase());

  /// Signs in whoever can read the mail to [email]; a code works once.
  (int, TokenPair) loginWithCode(String email, String code) {
    loginCalls++;
    if (code != emailCode || !_codesSent.remove(email.toLowerCase())) {
      throw ApiFailure(401, Codes.wrongCode, 'Wrong or used code');
    }
    var id = _accountOf(email)?.id;
    if (id == null) {
      id = 100 + _signedUp.length;
      _signedUp.add(MockUser(id, email, null, email.split('@').first));
    }
    return (id, _issue(id, ++_familySeq));
  }

  MockUser? _accountOf(String email) => allUsers
      .where((u) => !deletedUsers.contains(u.id) && u.email.toLowerCase() == email.toLowerCase())
      .firstOrNull;

  /// Signs in the person [identity] is about at [provider], and makes their
  /// account the first time.
  ///
  /// An existing account with the same email is joined only when both sides
  /// have checked that email. Otherwise whoever registered with somebody
  /// else's address, here or there, would share an account with them.
  (int, TokenPair) socialLogin(
    String provider,
    Identity identity, {
    String? name,
    String? authorizationCode,
  }) {
    loginCalls++;
    final key = '$provider:${identity.subject}';
    var id = _socialAccounts[key];
    if (id != null && deletedUsers.contains(id)) id = null;
    if (id == null) {
      final email = identity.email;
      final existing = allUsers
          .where((u) => !deletedUsers.contains(u.id) && email != null && u.email.toLowerCase() == email.toLowerCase())
          .firstOrNull;
      if (existing != null && !(identity.emailVerified && existing.emailConfirmed)) {
        throw ApiFailure(409, Codes.socialAccountExists, 'Sign in with your password first');
      }
      id = existing?.id ?? 100 + _signedUp.length;
      if (existing == null) {
        // Apple names the person only the first time, and to the app, not in
        // the token: a name the app sends is only ever a display name.
        _signedUp.add(
          MockUser(id, email ?? '', null, identity.name ?? name ?? '', emailConfirmed: identity.emailVerified),
        );
      }
      _socialAccounts[key] = id;
    }
    if (provider == 'apple' && authorizationCode != null) _appleCodes[id] = authorizationCode;
    return (id, _issue(id, ++_familySeq));
  }

  /// Rotates the refresh token. Presenting an already-used token revokes the
  /// whole family (token-theft detection).
  TokenPair refresh(String refreshToken) {
    refreshCalls++;
    final entry = _refresh[refreshToken];
    if (entry == null || _revokedFamilies.contains(entry.family) || deletedUsers.contains(entry.userId)) {
      throw ApiFailure(401, Codes.unauthorized, 'Invalid refresh token');
    }
    final successor = _refresh[entry.successor];
    if (entry.used &&
        successor != null &&
        !successor.used &&
        _clock().difference(entry.usedAt!) < _config.refreshReuseGrace) {
      // The answer was lost. Whoever holds the unused successor (a thief, or
      // a late answer) ends the family by using it.
      successor.used = true;
    } else if (entry.used) {
      _revokedFamilies.add(entry.family);
      throw ApiFailure(401, Codes.unauthorized, 'Refresh token reuse detected');
    }
    final pair = _issue(entry.userId, entry.family);
    entry
      ..used = true
      ..usedAt = _clock()
      ..successor = pair.refreshToken;
    return pair;
  }

  /// Ends the session of [refreshToken]: its whole family is revoked, so the
  /// family's refresh tokens, access tokens and signing keys stop working at
  /// once. An unknown token is ignored, so the answer says nothing about
  /// which tokens exist.
  void logout(String refreshToken) {
    final entry = _refresh[refreshToken];
    if (entry != null) _revokedFamilies.add(entry.family);
  }

  /// Turns biometric login on for one device of [userId].
  BiometricGrant enrollBiometric(int userId) {
    final id = _randomId();
    final token = _randomId();
    final expiresAt = _clock().toUtc().add(_config.biometricTokenTtl);
    _biometric[id] = _BiometricEnrollment(userId, _hash(token), expiresAt);
    return BiometricGrant(id, token, expiresAt);
  }

  /// Starts a new session with a device's biometric token. Every refusal has
  /// the same answer (`auth.007`), so it does not say whether the token was
  /// wrong, revoked or expired.
  ///
  /// The token stays the same after a login: it is already locked behind the
  /// device's biometrics, replacing it would ask the user for a second scan
  /// (Android prompts for a write too), and a lost response would lock them
  /// out. It ends on [revokeBiometric], account deletion, [revokeAll] or its
  /// expiry.
  (int, TokenPair) biometricLogin(String token) {
    loginCalls++;
    final hash = _hash(token);
    for (final e in _biometric.values) {
      if (e.tokenHash != hash) continue;
      if (deletedUsers.contains(e.userId) || !_clock().toUtc().isBefore(e.expiresAt)) break;
      return (e.userId, _issue(e.userId, ++_familySeq));
    }
    throw ApiFailure(401, Codes.biometricTokenRejected, 'Biometric login is no longer valid');
  }

  /// Turns one device's biometric login off. The id can only do this, and is
  /// as hard to guess as a token, so it works without a session: a device
  /// that has signed out, or changed hands, can still revoke its own.
  void revokeBiometric(String enrollmentId) => _biometric.remove(enrollmentId);

  String _randomId() => base64Url
      .encode(List<int>.generate(32, (_) => _random.nextInt(256)))
      .replaceAll('=', '');

  static String _hash(String token) => sha256.convert(utf8.encode(token)).toString();

  /// Ends every session at once (chaos `revoke_sessions`), as a backend does
  /// after a breach: every refresh token, access token and signing key
  /// issued so far stops working, and so does every biometric login. Signing
  /// in again starts a new session.
  void revokeAll() {
    _biometric.clear();
    for (var f = 1; f <= _familySeq; f++) {
      _revokedFamilies.add(f);
    }
  }

  /// Returns the user id for a valid bearer token, else throws 401.
  int authenticate(String? authorization) =>
      authenticateSession(authorization).userId;

  /// Deletes [userId]'s account: sign-in, refresh tokens, access tokens and
  /// signing keys and biometric logins all stop working.
  void deleteAccount(int userId) {
    deletedUsers.add(userId);
    _biometric.removeWhere((_, e) => e.userId == userId);
    final code = _appleCodes.remove(userId);
    if (code != null) revokedAtApple.add(code);
  }

  /// The signing key [id] while it is valid at [now], else null. A key of a
  /// revoked refresh family (token theft detected) is no longer valid.
  SigningKey? signingKey(String id, DateTime now) {
    final key = _signingKeys[id];
    if (key == null) return null;
    if (deletedUsers.contains(key.userId)) return null;
    if (!now.isBefore(key.expiresAt)) return null;
    if (_revokedFamilies.contains(key.family)) return null;
    return key;
  }

  /// Like [authenticate], with the token's refresh family.
  AuthSession authenticateSession(String? authorization) {
    if (authorization == null || !authorization.startsWith('Bearer ')) {
      throw ApiFailure(401, Codes.unauthorized, 'Missing bearer token');
    }
    final payload = _jwt.verify(authorization.substring(7));
    if (payload == null) {
      throw ApiFailure(401, Codes.unauthorized, 'Invalid token');
    }
    final exp = payload['exp'];
    final ep = payload['ep'];
    final sub = payload['sub'];
    final nowSecs = _clock().millisecondsSinceEpoch ~/ 1000;
    if (exp is! int || sub is! int || exp <= nowSecs) {
      throw ApiFailure(401, Codes.unauthorized, 'Token expired');
    }
    if (ep != epoch) {
      throw ApiFailure(401, Codes.unauthorized, 'Token revoked');
    }
    if (deletedUsers.contains(sub)) {
      throw ApiFailure(401, Codes.unauthorized, 'Account deleted');
    }
    final fam = payload['fam'];
    if (fam is int && _revokedFamilies.contains(fam)) {
      throw ApiFailure(401, Codes.unauthorized, 'Session ended');
    }
    return AuthSession(sub, fam is int ? fam : -1);
  }

  TokenPair _issue(int userId, int family) {
    final now = _clock().millisecondsSinceEpoch ~/ 1000;
    final access = _jwt.sign(<String, dynamic>{
      'sub': userId,
      'iat': now,
      'exp': now + _config.accessTokenTtl.inSeconds,
      'jti': '${++_seq}',
      'ep': epoch,
      'fam': family,
    });
    final refresh = 'rt_${userId}_${family}_${_seq}_${now.toRadixString(36)}';
    _refresh[refresh] = _RefreshEntry(userId, family);
    SigningKey? key;
    if (_config.issueSigningKeys) {
      key = SigningKey(
        'sk_${userId}_${family}_${++_keySeq}',
        List<int>.generate(32, (_) => _random.nextInt(256)),
        userId,
        family,
        _clock().toUtc().add(_config.signingKeyTtl),
      );
      _signingKeys[key.id] = key;
    }
    return TokenPair(access, refresh, key);
  }

  void reset() {
    _refresh.clear();
    _signingKeys.clear();
    _biometric.clear();
    _signedUp.clear();
    _codesSent.clear();
    _socialAccounts.clear();
    _appleCodes.clear();
    revokedAtApple.clear();
    _keySeq = 0;
    _revokedFamilies.clear();
    deletedUsers.clear();
    _seq = 0;
    _familySeq = 0;
    epoch = 0;
    refreshCalls = 0;
    loginCalls = 0;
  }
}
