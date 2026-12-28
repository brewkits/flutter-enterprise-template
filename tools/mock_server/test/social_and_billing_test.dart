import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late MockServer server;
  late TestClient c;

  setUp(() async {
    server = await MockServer.start();
    c = TestClient(server);
  });
  tearDown(() async {
    await c.close();
    await server.close();
  });

  const nonce = 'raw-nonce';
  final hashed = sha256.convert(utf8.encode(nonce)).toString();

  Future<Res> login(
    String provider,
    String idToken, {
    String sentNonce = nonce,
    Map<String, dynamic> more = const {},
  }) => c.send(
    'POST',
    '/v1/auth/social/login',
    authorized: false,
    body: {'provider': provider, 'id_token': idToken, 'nonce': sentNonce, ...more},
  );
  String token({
    String provider = 'google',
    String subject = 's-1',
    String? email = 'new@example.com',
    bool verified = true,
    String audience = IdentityProviders.audience,
    String? issuer,
    Duration lifetime = const Duration(hours: 1),
  }) => server.identity.issue(
    provider,
    subject: subject,
    nonce: hashed,
    email: email,
    emailVerified: verified,
    audience: audience,
    issuer: issuer,
    lifetime: lifetime,
  );

  group('sign-in with Google or Apple', () {
    test('makes one account, also when the email changes later', () async {
      final first = await login('google', token());
      expect(first.status, 200);
      final again = await login('google', token(email: 'renamed@example.com'));
      expect(again.data['id'], first.data['id']);
    });

    test('joins an account only when both sides checked the email', () async {
      expect((await login('google', token(email: 'Alice@example.com'))).data['id'], 1);
      final refused = await login('google', token(subject: 's-2', email: 'bob@example.com', verified: false));
      expect((refused.status, refused.errorCode), (409, Codes.socialAccountExists));
    });

    test('refuses a token that is not for this sign-in', () async {
      for (final (why, bad) in [
        ('another app', token(audience: 'other-app')),
        ('another issuer', token(issuer: 'https://evil.example')),
        ('expired', token(lifetime: const Duration(seconds: -1))),
        ('signed by the other provider', token(provider: 'apple')),
        ('not a token', 'x.y.z'),
      ]) {
        final r = await login('google', bad);
        expect((r.status, r.errorCode), (401, Codes.socialLoginRejected), reason: why);
      }
      expect((await login('google', token(), sentNonce: 'other')).status, 401, reason: 'replayed');
      expect((await login('myspace', token())).status, 400);
    });

    test('Apple: the name comes once, and deleting the account ends the sign-in at Apple', () async {
      final r = await login(
        'apple',
        token(provider: 'apple', email: null),
        more: {'full_name': 'Mai', 'authorization_code': 'code-1'},
      );
      c.accessToken = r.data['access_token'] as String;
      final profile = await c.send('GET', '/v1/users/${r.data['id']}');
      expect(profile.data['name'], 'Mai');
      await c.send('DELETE', '/v1/account');
      expect(server.auth.revokedAtApple, ['code-1']);
      // The same person again starts afresh.
      final again = await login('apple', token(provider: 'apple', email: null));
      expect(again.data['id'], isNot(r.data['id']));
    });
  });

  group('subscriptions', () {
    Future<Res> redeem(String purchase, {String product = 'pro_month'}) => c.send(
      'POST',
      '/v1/subscription/purchases',
      body: {'store': 'google_play', 'product_id': product, 'purchase_token': purchase},
    );
    DateTime inDays(int days) => DateTime.now().add(Duration(days: days));

    test('a purchase is granted once, to the account it was bought for', () async {
      await c.login('alice@example.com');
      final account = (await c.send('GET', '/v1/subscription')).data['account_token'] as String;
      final purchase = server.billing.sell('pro_month', expiresAt: inDays(30), accountToken: account);
      final granted = await redeem(purchase);
      expect(granted.data['active'], isTrue);
      expect((await redeem(purchase)).data, granted.data);

      await c.login('bob@example.com');
      expect((await redeem(purchase)).errorCode, Codes.purchaseOfAnotherAccount);
      expect((await c.send('GET', '/v1/subscription')).data['active'], isFalse);
    });

    test('unpaid, unknown and expired purchases grant nothing', () async {
      await c.login('alice@example.com');
      final pending = server.billing.sell('pro_month', expiresAt: inDays(30), paid: false);
      expect((await redeem(pending)).errorCode, Codes.purchasePending);
      expect((await redeem('made-up')).errorCode, Codes.purchaseRejected);
      expect((await redeem(pending, product: 'pro_year')).errorCode, Codes.purchaseRejected);
      final old = server.billing.sell('pro_month', expiresAt: inDays(-1));
      expect((await redeem(old)).data['active'], isFalse);
    });
  });
}
