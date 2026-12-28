import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'auth.dart';
import 'billing.dart';
import 'chaos.dart';
import 'config.dart';
import 'envelope.dart';
import 'hmac_verifier.dart';
import 'idempotency.dart';
import 'identity.dart';
import 'ledger.dart';
import 'samples.dart';
import 'shop.dart';

/// One entry of the public API surface. The OpenAPI document is checked
/// against this list (test/contract_test.dart) so they cannot drift apart.
class ApiRoute {
  const ApiRoute(
    this.method,
    this.pattern, {
    this.auth = true,
    this.signed = true,
    this.mutating = false,
  });

  final String method;
  final String pattern;
  final bool auth;
  final bool signed;

  /// Mutating routes are eligible for the "drop response after commit" fault.
  final bool mutating;

  String get id => '$method $pattern';

  RegExp get regExp => RegExp(
    '^${pattern.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => '(?<${m[1]}>[^/]+)')}\$',
  );
}

const List<ApiRoute> kApiRoutes = <ApiRoute>[
  ApiRoute('GET', '/v1/health', auth: false, signed: false),
  ApiRoute('POST', '/v1/auth/login', auth: false),
  ApiRoute('POST', '/v1/auth/social/login', auth: false),
  ApiRoute('POST', '/v1/auth/register', auth: false),
  ApiRoute('POST', '/v1/auth/code/request', auth: false),
  ApiRoute('POST', '/v1/auth/code/login', auth: false),
  ApiRoute('POST', '/v1/auth/token/refresh', auth: false),
  ApiRoute('POST', '/v1/auth/logout', auth: false),
  ApiRoute('POST', '/v1/auth/biometric/enroll'),
  ApiRoute('POST', '/v1/auth/biometric/login', auth: false),
  ApiRoute('POST', '/v1/auth/biometric/revoke', auth: false),
  ApiRoute('GET', '/v1/users/{id}'),
  ApiRoute('DELETE', '/v1/account', mutating: true),
  ApiRoute('GET', '/v1/subscription'),
  ApiRoute('POST', '/v1/subscription/purchases', mutating: true),
  ApiRoute('GET', '/v1/wallet/accounts'),
  ApiRoute('GET', '/v1/wallet/accounts/{id}/transactions'),
  ApiRoute('POST', '/v1/transfers', mutating: true),
  ApiRoute('GET', '/v1/transfers/{id}'),
  ApiRoute('GET', '/v1/cards'),
  ApiRoute('POST', '/v1/cards/{id}/freeze', mutating: true),
  ApiRoute('POST', '/v1/cards/{id}/unfreeze', mutating: true),
  ApiRoute('GET', '/v1/promotions'),
  ApiRoute('GET', '/v1/home'),
  ApiRoute('GET', '/v1/setting/app_settings'),
  // Pop-up shop ("Quầy") demo.
  ApiRoute('GET', '/v1/shop/catalog'),
  ApiRoute('GET', '/v1/shop/orders'),
  ApiRoute('POST', '/v1/shop/orders', mutating: true),
  ApiRoute('GET', '/v1/shop/orders/stream'),
  ApiRoute('GET', '/v1/shop/orders/{id}'),
  ApiRoute('POST', '/v1/shop/orders/{id}/pay', mutating: true),
  ApiRoute('POST', '/v1/shop/orders/{id}/status', mutating: true),
  ApiRoute('POST', '/v1/shop/shifts/{id}/close', mutating: true),
  ApiRoute('GET', '/v1/shop/shifts/{id}'),
  ApiRoute('GET', '/v1/store/products', auth: false),
  ApiRoute('POST', '/v1/store/orders', mutating: true),
  ApiRoute('GET', '/v1/news', auth: false),
  ApiRoute('GET', '/v1/news/{id}', auth: false),
];

class _Reply {
  _Reply(this.status, this.body, {this.headers = const <String, String>{}});

  final int status;
  final Map<String, dynamic> body;
  final Map<String, String> headers;
}

class _Ctx {
  _Ctx({
    required this.req,
    required this.path,
    required this.params,
    required this.rawBody,
    required this.headers,
    required this.userId,
  });

  final HttpRequest req;
  final String path;
  final Map<String, String> params;
  final String rawBody;
  final Map<String, String> headers;
  final int? userId;

  Map<String, dynamic> json() {
    if (rawBody.isEmpty) {
      throw ApiFailure(400, Codes.badRequest, 'Body required');
    }
    try {
      final d = jsonDecode(rawBody);
      if (d is Map<String, dynamic>) return d;
    } on FormatException {
      // fall through
    }
    throw ApiFailure(400, Codes.badRequest, 'Malformed JSON body');
  }
}

/// Stateful fake backend. See README.md.
class MockServer {
  MockServer._(this._http, this.config)
    : chaos = ChaosState(config.chaosSeed),
      hmac = HmacVerifier(
        apiKey: config.apiKey,
        tolerance: config.hmacTolerance,
      ) {
    shop.onEvent = _broadcast;
  }

  final HttpServer _http;
  final ServerConfig config;
  final ChaosState chaos;
  late final AuthService auth = AuthService(config, clock: () => _serverNow);
  final HmacVerifier hmac;

  /// Google's and Apple's side of signing in.
  late final IdentityProviders identity = IdentityProviders(clock: () => _serverNow);

  /// The stores' side of subscriptions, and what was granted from them.
  final Billing billing = Billing();
  final Ledger ledger = Ledger();
  final IdempotencyStore idempotency = IdempotencyStore();
  final Shop shop = Shop();
  final Store store = Store();
  final List<_EventStream> _streams = <_EventStream>[];
  final Map<String, int> stats = <String, int>{};

  static Future<MockServer> start({
    int port = 0,
    ServerConfig config = const ServerConfig(),
  }) async {
    final http = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    final server = MockServer._(http, config);
    http.listen(server._handle);
    return server;
  }

  int get port => _http.port;
  Uri get baseUri => Uri.parse('http://127.0.0.1:$port');

  Future<void> close() async {
    await _dropStreams();
    await _http.close(force: true);
  }

  void _inc(String name) => stats[name] = (stats[name] ?? 0) + 1;

  DateTime get _serverNow => DateTime.now().toUtc().add(
    Duration(milliseconds: chaos.clockSkewMs),
  );

  void resetAll() {
    ledger.seed();
    shop.seed();
    idempotency.clear();
    auth.reset();
    billing.reset();
    store.reset();
    hmac.reset();
    chaos.reset();
    stats.clear();
    analyticsEvents.clear();
  }

  /// Analytics events the app sent (`POST /__telemetry`), newest last, at
  /// most 50: what left the device, for the cockpit to show next to the
  /// user's consent.
  final List<Map<String, dynamic>> analyticsEvents = <Map<String, dynamic>>[];

  // ── request pipeline ──────────────────────────────────────────────────────

  Future<void> _handle(HttpRequest req) async {
    try {
      final rawBody = await utf8.decoder.bind(req).join();
      final path = req.uri.path;

      if (path.startsWith('/__')) {
        await _control(req, path, rawBody);
        return;
      }
      if (path.startsWith('/cdn/')) {
        await _cdn(req, path);
        return;
      }
      if (path.startsWith('/partner/')) {
        await _partner(req, path);
        return;
      }

      _inc('requests');
      final headers = <String, String>{};
      req.headers.forEach((name, values) => headers[name] = values.join(','));

      // Match the route first: unknown paths are 404 without chaos.
      ApiRoute? route;
      Map<String, String> params = <String, String>{};
      for (final r in kApiRoutes) {
        if (r.method != req.method) continue;
        final m = r.regExp.firstMatch(path);
        if (m != null) {
          route = r;
          params = <String, String>{
            for (final name in m.groupNames) name: m.namedGroup(name)!,
          };
          break;
        }
      }
      if (route == null) {
        await _send(req, _Reply(404, errorBody(Codes.notFound, 'Not found')));
        return;
      }

      // A release the backend no longer supports is refused before anything
      // else, so it changes nothing; the app shows its update screen.
      if (chaos.tooOld(headers['x-app-version'])) {
        _inc('upgrade_required');
        await _send(
          req,
          _Reply(426, errorBody(Codes.upgradeRequired, 'This app version is no longer supported')),
        );
        return;
      }

      // Chaos (network / infrastructure faults) happens before app logic.
      if (route.signed) {
        if (chaos.closeNext > 0) {
          chaos.closeNext--;
          await _kill(req, 'closed_before_processing');
          return;
        }
        if (chaos.latencyMs > 0) {
          await Future<void>.delayed(Duration(milliseconds: chaos.latencyMs));
        }
        if (chaos.failNext > 0) {
          chaos.failNext--;
          _inc('chaos_failures');
          await _send(
            req,
            _Reply(chaos.failStatus, errorBody(Codes.unavailable, 'Chaos failure')),
          );
          return;
        }
        if (chaos.roll()) {
          _inc('chaos_failures');
          await _send(
            req,
            _Reply(chaos.failStatus, errorBody(Codes.unavailable, 'Chaos failure')),
          );
          return;
        }
        final prefix = chaos.rejectPathPrefix;
        if (prefix != null && path.startsWith(prefix)) {
          _inc('chaos_rejections');
          await _send(
            req,
            _Reply(
              chaos.rejectStatus,
              errorBody(Codes.unprocessable, 'Rejected by policy'),
            ),
          );
          return;
        }
      }

      // Security.
      if (route.signed && config.requireApiKey) {
        if (headers['x-api-key'] != config.apiKey) {
          _inc('api_key_failures');
          throw ApiFailure(401, Codes.unauthorized, 'Bad API key');
        }
      }
      SigningKey? sessionKey;
      if (route.signed && config.requireHmac) {
        final version = headers['x-signature-version'];
        try {
          if (version == '2') {
            final keyId = headers['x-key-id'];
            final key = keyId == null ? null : auth.signingKey(keyId, _serverNow);
            if (key == null) {
              throw ApiFailure(
                401,
                Codes.unknownSigningKey,
                'Unknown or expired signing key',
              );
            }
            hmac.verifyV2(
              method: req.method,
              path: path,
              query: req.uri.queryParametersAll,
              rawBody: rawBody,
              headers: headers,
              serverNow: _serverNow,
              secret: key.secret,
            );
            sessionKey = key;
            _inc('signed_v2');
          } else if (config.appKeySignatureRetired) {
            if (route.auth || headers['x-signature'] != null) {
              throw ApiFailure(
                401,
                Codes.sessionSignatureRequired,
                route.auth ? 'Session signature (v2) required' : 'App-key signature (v1) is retired',
              );
            }
            _inc('unsigned_public');
          } else {
            if (route.auth && config.requireSessionSignature) {
              throw ApiFailure(
                401,
                Codes.sessionSignatureRequired,
                'Session signature (v2) required',
              );
            }
            hmac.verify(
              rawPath: req.uri.hasQuery ? '$path?${req.uri.query}' : path,
              path: path,
              query: req.uri.queryParametersAll,
              rawBody: rawBody,
              headers: headers,
              serverNow: _serverNow,
            );
            _inc('signed_v1');
          }
        } on ApiFailure {
          _inc('hmac_failures');
          rethrow;
        }
      }
      int? userId;
      if (route.auth) {
        final AuthSession session;
        try {
          session = auth.authenticateSession(headers['authorization']);
        } on ApiFailure {
          _inc('auth_failures');
          rethrow;
        }
        userId = session.userId;
        // A v2 key signs only for the session it was issued to.
        if (sessionKey != null &&
            (sessionKey.userId != session.userId ||
                sessionKey.family != session.family)) {
          _inc('hmac_failures');
          throw ApiFailure(
            401,
            Codes.signingKeyNotForSession,
            'Signing key does not belong to this session',
          );
        }
      }

      final ctx = _Ctx(
        req: req,
        path: path,
        params: params,
        rawBody: rawBody,
        headers: headers,
        userId: userId,
      );
      if (route.id == 'GET /v1/shop/orders/stream') {
        await _openStream(ctx);
        return;
      }
      await chaos.gate?.call(route.id, processed: false);
      final reply = await _dispatch(route, ctx);
      await chaos.gate?.call(route.id, processed: true);

      if (route.mutating && chaos.dropAfterCommitNext > 0) {
        chaos.dropAfterCommitNext--;
        await _kill(req, 'dropped_after_commit');
        return;
      }
      await _send(req, reply);
    } on ApiFailure catch (e) {
      await _send(req, _Reply(e.status, errorBody(e.code, e.message)));
    } on Object catch (e, s) {
      stderr.writeln('mock_server: unhandled $e\n$s');
      try {
        await _send(req, _Reply(500, errorBody(Codes.serverError, 'Internal error')));
      } on Object {
        // Connection already gone.
      }
    }
  }

  _Reply _signedIn((int, TokenPair) session, {int status = 200}) => _Reply(
    status,
    okBody(<String, dynamic>{'id': session.$1, ...session.$2.toJson(), 'user_type': 'customer'}),
  );

  static List<String> _strings(Map<String, dynamic> body, List<String> names) => [
    for (final name in names)
      if (body[name] case final String value) value else throw ApiFailure(400, Codes.badRequest, '$name required'),
  ];

  Future<_Reply> _dispatch(ApiRoute route, _Ctx c) async {
    switch (route.id) {
      case 'GET /v1/health':
        return _Reply(200, okBody(<String, dynamic>{
          'status': 'ok',
          'time': _serverNow.toIso8601String(),
        }));
      case 'POST /v1/auth/login':
        final b = c.json();
        final email = b['email'];
        final password = b['password'];
        if (email is! String || password is! String) {
          throw ApiFailure(400, Codes.badRequest, 'email/password required');
        }
        final pair = auth.login(email, password);
        return _signedIn((auth.authenticate('Bearer ${pair.accessToken}'), pair));
      case 'POST /v1/auth/social/login':
        final b = c.json();
        final provider = b['provider'];
        final idToken = b['id_token'];
        final nonce = b['nonce'];
        if (provider is! String || idToken is! String || nonce is! String) {
          throw ApiFailure(400, Codes.badRequest, 'provider, id_token, nonce required');
        }
        final (userId, pair) = auth.socialLogin(
          provider,
          identity.verify(provider, idToken, nonce),
          name: b['full_name'] as String?,
          authorizationCode: b['authorization_code'] as String?,
        );
        return _Reply(200, okBody(<String, dynamic>{
          'id': userId,
          ...pair.toJson(),
          'user_type': 'customer',
        }));
      case 'POST /v1/auth/register':
        final [name, email, password] = _strings(c.json(), ['name', 'email', 'password']);
        return _signedIn(auth.register(name, email, password), status: 201);
      case 'POST /v1/auth/code/request':
        auth.sendCode(_strings(c.json(), ['email']).single);
        // The same answer for an unknown address: it says nothing about who
        // has an account.
        return _Reply(202, okBody(<String, dynamic>{'status': 'sent'}));
      case 'POST /v1/auth/code/login':
        final [email, otp] = _strings(c.json(), ['email', 'otp']);
        return _signedIn(auth.loginWithCode(email, otp));
      case 'GET /v1/store/products':
        return _Reply(200, okBody(<String, dynamic>{'products': store.products}));
      case 'POST /v1/store/orders':
        return _idempotent(c, () => _Reply(201, okBody(store.order(c.userId!, c.json()))));
      case 'GET /v1/news':
        return _Reply(200, okBody(<String, dynamic>{'articles': News.headlines()}));
      case 'GET /v1/news/{id}':
        // Open to all, and more open to a subscriber.
        final bearer = c.headers['authorization'];
        final reader = bearer == null ? null : auth.authenticate(bearer);
        final subscribed = reader != null && billing.entitlementOf(reader, _serverNow)['active'] == true;
        return _Reply(200, okBody(News.article(c.params['id'], subscribed: subscribed)));
      case 'GET /v1/subscription':
        return _Reply(200, okBody(billing.entitlementOf(c.userId!, _serverNow)));
      case 'POST /v1/subscription/purchases':
        final b = c.json();
        final store = b['store'];
        final productId = b['product_id'];
        final token = b['purchase_token'];
        if (store is! String || productId is! String || token is! String) {
          throw ApiFailure(400, Codes.badRequest, 'store, product_id, purchase_token required');
        }
        billing.redeem(c.userId!, store: store, productId: productId, token: token);
        return _Reply(200, okBody(billing.entitlementOf(c.userId!, _serverNow)));
      case 'POST /v1/auth/token/refresh':
        final b = c.json();
        final token = b['refresh_token'];
        if (token is! String) {
          throw ApiFailure(400, Codes.badRequest, 'refresh_token required');
        }
        final pair = auth.refresh(token);
        return _Reply(200, okBody(pair.toJson()));
      case 'POST /v1/auth/logout':
        final b = c.json();
        final token = b['refresh_token'];
        if (token is! String) {
          throw ApiFailure(400, Codes.badRequest, 'refresh_token required');
        }
        auth.logout(token);
        return _Reply(200, okBody(<String, dynamic>{'status': 'logged_out'}));
      case 'POST /v1/auth/biometric/enroll':
        return _Reply(200, okBody(auth.enrollBiometric(c.userId!).toJson()));
      case 'POST /v1/auth/biometric/login':
        final token = c.json()['biometric_token'];
        if (token is! String) {
          throw ApiFailure(400, Codes.badRequest, 'biometric_token required');
        }
        final (userId, pair) = auth.biometricLogin(token);
        return _Reply(200, okBody(<String, dynamic>{
          'id': userId,
          ...pair.toJson(),
          'user_type': 'customer',
        }));
      case 'POST /v1/auth/biometric/revoke':
        final id = c.json()['enrollment_id'];
        if (id is! String) {
          throw ApiFailure(400, Codes.badRequest, 'enrollment_id required');
        }
        auth.revokeBiometric(id);
        return _Reply(200, okBody(<String, dynamic>{'status': 'revoked'}));
      case 'GET /v1/users/{id}':
        final id = int.tryParse(c.params['id'] ?? '');
        final user = id == null ? null : auth.findUser(id);
        if (user == null || user.id != c.userId) {
          throw ApiFailure(404, Codes.notFound, 'Unknown user');
        }
        return _Reply(200, okBody(<String, dynamic>{
          'id': user.id,
          'email': user.email,
          'name': user.name,
        }));
      case 'DELETE /v1/account':
        auth.deleteAccount(c.userId!);
        return _Reply(200, okBody(<String, dynamic>{'status': 'deleted'}));
      case 'GET /v1/wallet/accounts':
        return _Reply(200, okBody(
          ledger.accountsOf(c.userId!).map((a) => a.toJson()).toList(),
        ));
      case 'GET /v1/wallet/accounts/{id}/transactions':
        final acc = ledger.accounts[c.params['id']];
        if (acc == null || acc.ownerId != c.userId) {
          throw ApiFailure(404, Codes.unknownAccount, 'Unknown account');
        }
        final q = c.req.uri.queryParameters;
        final limit = (int.tryParse(q['limit'] ?? '') ?? 20).clamp(1, 100);
        final items = ledger.history(acc.id, limit: limit + 1, cursor: q['cursor']);
        final page = items.take(limit).toList();
        return _Reply(200, okBody(<String, dynamic>{
          'items': page.map((t) => t.toJson()).toList(),
          'next_cursor': items.length > limit ? page.last.id : null,
        }));
      case 'POST /v1/transfers':
        return _transfer(c);
      case 'GET /v1/transfers/{id}':
        final txn = ledger.txns.where((t) => t.id == c.params['id']).firstOrNull;
        final owned = txn != null &&
            ledger.accounts[txn.fromAccountId]?.ownerId == c.userId;
        if (!owned) throw ApiFailure(404, Codes.notFound, 'Unknown transfer');
        return _Reply(200, okBody(txn.toJson()));
      case 'GET /v1/cards':
        return _Reply(200, okBody(
          ledger.cards.values
              .where((k) => k.ownerId == c.userId)
              .map((k) => k.toJson())
              .toList(),
        ));
      case 'POST /v1/cards/{id}/freeze':
      case 'POST /v1/cards/{id}/unfreeze':
        final card = ledger.cards[c.params['id']];
        if (card == null || card.ownerId != c.userId) {
          throw ApiFailure(404, Codes.notFound, 'Unknown card');
        }
        card.frozen = route.id.endsWith('/freeze');
        return _Reply(200, okBody(card.toJson()));
      case 'GET /v1/home':
        final user = auth.findUser(c.userId!)!;
        return _Reply(200, okBody(<String, dynamic>{
          'greeting': 'Welcome back, ${user.name}',
          'unread_notifications_count': 0,
        }));
      case 'GET /v1/setting/app_settings':
        return _Reply(200, okBody(<Map<String, dynamic>>[
          <String, dynamic>{'key': 'cloud_front_url', 'value': 'http://127.0.0.1:$port/cdn'},
          <String, dynamic>{'key': 'number_file_attach', 'value': '10'},
          <String, dynamic>{'key': 'total_file_length_attach', 'value': '20'},
        ]));
      case 'GET /v1/promotions':
        final variant = c.userId!.isEven ? 'B' : 'A';
        return _Reply(200, okBody(<String, dynamic>{
          'experiment': <String, dynamic>{'key': 'home_banner', 'variant': variant},
          'layout': <String, dynamic>{
            'type': 'column',
            'props': <String, dynamic>{
              'children': <Map<String, dynamic>>[
                <String, dynamic>{
                  'type': 'text',
                  'props': <String, dynamic>{
                    'text': variant == 'A'
                        ? 'Send money free this week'
                        : 'Zero fees on your first 3 transfers',
                  },
                },
              ],
            },
          },
        }));
      case 'GET /v1/shop/catalog':
        return _Reply(200, okBody(shop.catalogJson()));
      case 'GET /v1/shop/orders':
        final open = c.req.uri.queryParameters['open'] == 'true';
        return _Reply(200, okBody(shop.listJson(c.userId!, openOnly: open)));
      case 'POST /v1/shop/orders':
        return _idempotent(c, () {
          final order = shop.placeOrder(
            ownerId: c.userId!,
            body: c.json(),
            now: _serverNow,
          );
          return _Reply(201, okBody(order.toJson()));
        });
      case 'GET /v1/shop/orders/{id}':
        return _Reply(200, okBody(shop.orderOf(c.userId!, c.params['id']).toJson()));
      case 'POST /v1/shop/orders/{id}/pay':
        return _idempotent(c, () => _pay(c));
      case 'GET /v1/shop/shifts/{id}':
        final report = shop.shiftReports[c.params['id']];
        if (report == null || report['owner_id'] != c.userId) {
          throw ApiFailure(404, Codes.notFound, 'Shift not closed');
        }
        return _Reply(200, okBody(Map<String, dynamic>.of(report)..remove('owner_id')));
      case 'POST /v1/shop/shifts/{id}/close':
        return _idempotent(
          c,
          () => _Reply(
            200,
            okBody(Map<String, dynamic>.of(shop.closeShift(
              ownerId: c.userId!,
              shiftId: c.params['id'],
              body: c.json(),
              now: _serverNow,
            ))..remove('owner_id')),
          ),
        );
      case 'POST /v1/shop/orders/{id}/status':
        final order = shop.setStatus(c.userId!, c.params['id'], c.json()['status']);
        return _Reply(200, okBody(order.toJson()));
    }
    throw ApiFailure(404, Codes.notFound, 'Not found');
  }

  /// Charges the payer's wallet for an accepted, unpaid order.
  ///
  /// The order's own state is the second guard against a double charge: even
  /// a retry with a NEW idempotency key finds the order paid and is refused
  /// with [ShopCodes.alreadyPaid] instead of moving money again.
  _Reply _pay(_Ctx c) {
    _inc('shop_pay_attempts');
    final order = shop.orders[c.params['id']];
    if (order == null || order.ownerId != c.userId) {
      throw ApiFailure(422, ShopCodes.notPayable, 'Unknown order');
    }
    if (order.paymentTxnId != null) {
      throw ApiFailure(422, ShopCodes.alreadyPaid, 'Order already paid');
    }
    final body = c.json();
    final payer = body['payer_account_id'];
    final token = body['pay_token'];
    if (payer is! String || token is! String) {
      throw ApiFailure(400, Codes.badRequest, 'payer_account_id, pay_token required');
    }
    if (Shop.payTokens[payer] != token) {
      throw ApiFailure(422, ShopCodes.badPayToken, 'Payment token refused');
    }
    final payerAccount = ledger.accounts[payer];
    if (payerAccount == null) {
      throw ApiFailure(422, Codes.unknownAccount, 'Unknown payer account');
    }
    final txn = ledger.transfer(
      ownerId: payerAccount.ownerId,
      fromAccountId: payer,
      toAccountId: Shop.merchantAccountId,
      amountMinor: order.totalMinor,
      memo: 'Order ${order.id}',
      idempotencyKey: c.headers['x-idempotency-key']!,
      now: _serverNow,
    );
    shop.markPaid(order, txn.id);
    return _Reply(201, okBody(order.toJson()));
  }

  /// Runs [handler] at most once per `(user, X-Idempotency-Key)`: a replay of
  /// the same key gets the stored answer, the same key with another body 422,
  /// and a key still in flight 409 with `Retry-After` (same rules as
  /// `POST /v1/transfers`).
  Future<_Reply> _idempotent(_Ctx c, _Reply Function() handler) async {
    final userId = c.userId!;
    final key = c.headers['x-idempotency-key'];
    if (key == null || key.isEmpty) {
      throw ApiFailure(400, Codes.badRequest, 'X-Idempotency-Key required');
    }
    final fp = IdempotencyStore.fingerprint(
      'POST',
      c.path,
      hmac.canonicalBody(c.rawBody),
    );
    final IdempotencyRecord? replay;
    try {
      replay = idempotency.begin(userId, key, fp);
    } on ApiFailure catch (e) {
      return _Reply(
        e.status,
        errorBody(e.code, e.message),
        headers: e.status == 409
            ? <String, String>{'retry-after': '1'}
            : const <String, String>{},
      );
    }
    if (replay != null) {
      _inc('idempotent_replays');
      return _Reply(
        replay.status!,
        replay.body!,
        headers: <String, String>{'idempotent-replayed': 'true'},
      );
    }
    try {
      if (chaos.processingDelayMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: chaos.processingDelayMs));
      }
      final reply = handler();
      idempotency.complete(userId, key, reply.status, reply.body);
      return reply;
    } on ApiFailure catch (e) {
      final reply = _Reply(e.status, errorBody(e.code, e.message));
      idempotency.complete(userId, key, reply.status, reply.body);
      return reply;
    } on Object {
      idempotency.abandon(userId, key);
      rethrow;
    }
  }

  // ── order event stream (SSE) ──────────────────────────────────────────────

  /// `GET /v1/shop/orders/stream`: Server-Sent Events of the caller's orders.
  ///
  /// With `Last-Event-ID` (header, or `last_event_id` query for clients that
  /// cannot set headers) the events after that id are replayed first, so a
  /// reconnect loses nothing. When that id is older than the buffer, a
  /// `reset` event tells the client to reload the full state.
  Future<void> _openStream(_Ctx c) async {
    _inc('stream_connections');
    final res = c.req.response;
    res
      ..statusCode = 200
      ..bufferOutput = false;
    res.headers
      ..contentType = ContentType('text', 'event-stream', charset: 'utf-8')
      ..date = _serverNow
      ..set('cache-control', 'no-cache');
    final stream = _EventStream(c.userId!, res);
    _streams.add(stream);
    res.done.whenComplete(() => _streams.remove(stream)).ignore();

    // Comment first: flushes the headers so the client knows it is connected.
    stream.write(': connected ${shop.lastEventId}\n\n');
    final lastId = int.tryParse(
      c.headers['last-event-id'] ?? c.req.uri.queryParameters['last_event_id'] ?? '',
    );
    if (lastId != null) {
      final missed = shop.eventsAfter(c.userId!, lastId);
      if (missed == null) {
        stream.write('id: ${shop.lastEventId}\nevent: reset\ndata: {}\n\n');
      } else {
        missed.forEach(stream.send);
        _incBy('stream_events_replayed', missed.length);
      }
    }
    stream.heartbeat = Timer.periodic(
      const Duration(seconds: 15),
      (_) => stream.write(': ping\n\n'),
    );
  }

  void _broadcast(ShopEvent event) {
    for (final s in List<_EventStream>.of(_streams)) {
      if (s.userId == event.ownerId) {
        s.send(event);
        _inc('stream_events_sent');
      }
    }
  }

  /// Ends every open event stream, as `POST /__chaos {"drop_streams": true}`
  /// does. For tests that hold the server in process.
  Future<void> dropStreams() => _dropStreams();

  /// Ends every open event stream (chaos `drop_streams`).
  Future<void> _dropStreams() async {
    final open = List<_EventStream>.of(_streams);
    _streams.clear();
    for (final s in open) {
      await s.close();
    }
    _incBy('streams_dropped', open.length);
  }

  void _incBy(String name, int n) {
    if (n > 0) stats[name] = (stats[name] ?? 0) + n;
  }

  // ── fake partner host (`/partner/*`): a third party's API ─────────────────
  // Plain JSON, no {data, error} envelope, no auth, no signing: what an app
  // gets from someone else's service. The partner demo calls it through a
  // custom-host Dio, so the demo works offline against this server.

  static const _partnerTodos = <int, Map<String, Object>>{
    1: {'id': 1, 'title': 'Reconcile the partner stock feed', 'completed': false},
    2: {'id': 2, 'title': 'Send the weekly sales export', 'completed': true},
  };

  Future<void> _partner(HttpRequest req, String path) async {
    final res = req.response;
    final match = RegExp(r'^/partner/todos/(\d+)$').firstMatch(path);
    final todo = match == null ? null : _partnerTodos[int.parse(match.group(1)!)];
    if (req.method != 'GET' || todo == null) {
      res.statusCode = 404;
      await res.close();
      return;
    }
    res.headers.contentType = ContentType.json;
    res.write(jsonEncode(todo));
    await res.close();
  }

  // ── fake CDN for OTA modules (`/cdn/*`, unsigned, no envelope) ────────────

  Future<void> _cdn(HttpRequest req, String path) async {
    final res = req.response;
    if (path == '/cdn/modules/manifest.json') {
      final base = 'http://127.0.0.1:$port/cdn/modules';
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode(<Map<String, dynamic>>[
        for (final m in shop.modules.values)
          <String, dynamic>{
            'name': m.name,
            'version': '${m.version}',
            'sdui_url': '$base/${m.name}.json',
            'checksum': 'sha256:${m.checksum}',
          },
      ]));
      await res.close();
      return;
    }
    final match = RegExp(r'^/cdn/modules/([\w-]+)\.json$').firstMatch(path);
    final module = match == null ? null : shop.modules[match.group(1)];
    if (module == null) {
      res.statusCode = 404;
      await res.close();
      return;
    }
    var body = module.body;
    if (chaos.corruptModuleNext > 0) {
      chaos.corruptModuleNext--;
      _inc('modules_corrupted');
      // Same length, one character changed: only the checksum can tell.
      body = body.replaceFirst('"', "'");
    }
    res.headers.contentType = ContentType.json;
    res.write(body);
    await res.close();
  }

  Future<_Reply> _transfer(_Ctx c) async {
    _inc('transfer_attempts');
    final userId = c.userId!;
    final key = c.headers['x-idempotency-key'];
    if (key == null || key.isEmpty) {
      throw ApiFailure(400, Codes.badRequest, 'X-Idempotency-Key required');
    }
    final body = c.json();
    final fp = IdempotencyStore.fingerprint(
      'POST',
      c.path,
      hmac.canonicalBody(c.rawBody),
    );

    final IdempotencyRecord? replay;
    try {
      replay = idempotency.begin(userId, key, fp);
    } on ApiFailure catch (e) {
      return _Reply(
        e.status,
        errorBody(e.code, e.message),
        headers: e.status == 409
            ? <String, String>{'retry-after': '1'}
            : const <String, String>{},
      );
    }
    if (replay != null) {
      _inc('idempotent_replays');
      return _Reply(
        replay.status!,
        replay.body!,
        headers: <String, String>{'idempotent-replayed': 'true'},
      );
    }

    try {
      if (chaos.processingDelayMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: chaos.processingDelayMs));
      }
      final from = body['from_account_id'];
      final to = body['to_account_id'];
      final amount = body['amount_minor'];
      final memo = body['memo'] ?? '';
      if (from is! String || to is! String || amount is! int || memo is! String) {
        throw ApiFailure(400, Codes.badRequest, 'Invalid transfer payload');
      }
      if (memo.length > 140) {
        throw ApiFailure(422, Codes.invalidAmount, 'Memo too long');
      }
      final currency = body['currency'];
      final src = ledger.accounts[from];
      if (currency is String && src != null && src.currency != currency) {
        throw ApiFailure(422, Codes.currencyMismatch, 'Currency mismatch');
      }
      final txn = ledger.transfer(
        ownerId: userId,
        fromAccountId: from,
        toAccountId: to,
        amountMinor: amount,
        memo: memo,
        idempotencyKey: key,
        now: _serverNow,
      );
      final reply = _Reply(201, okBody(txn.toJson()));
      idempotency.complete(userId, key, reply.status, reply.body);
      return reply;
    } on ApiFailure catch (e) {
      // Deterministic business/validation outcomes are stored so a replay of
      // the same key returns the same answer.
      final reply = _Reply(e.status, errorBody(e.code, e.message));
      idempotency.complete(userId, key, reply.status, reply.body);
      return reply;
    } on Object {
      idempotency.abandon(userId, key);
      rethrow;
    }
  }

  // ── control plane (`/__*`) ────────────────────────────────────────────────

  Future<void> _control(HttpRequest req, String path, String rawBody) async {
    Map<String, dynamic> json() {
      if (rawBody.isEmpty) return <String, dynamic>{};
      final d = jsonDecode(rawBody);
      return d is Map<String, dynamic> ? d : <String, dynamic>{};
    }

    switch ('${req.method} $path') {
      case 'POST /__chaos':
        final j = json();
        if (j['reset'] == true) chaos.reset();
        chaos.apply(j);
        if (j['expire_tokens'] == true) auth.epoch++;
        if (j['revoke_sessions'] == true) auth.revokeAll();
        if (j['drop_streams'] == true) await _dropStreams();
        await _send(req, _Reply(200, okBody(chaos.toJson())));
      case 'GET /__chaos':
        await _send(req, _Reply(200, okBody(chaos.toJson())));
      case 'POST /__reset':
        resetAll();
        await _send(req, _Reply(200, okBody(<String, dynamic>{'reset': true})));
      case 'GET /__state':
        await _send(req, _Reply(200, okBody(<String, dynamic>{
          'accounts': ledger.accounts.values.map((a) => a.toJson()).toList(),
          'totals_by_currency': ledger.totalsByCurrency(),
          'initial_totals_by_currency': ledger.initialTotals,
          'txn_count': ledger.txns.length,
          'txns': ledger.txns.map((t) => t.toJson()).toList(),
        })));
      case 'POST /__modules':
        final j = json();
        final name = j['name'];
        final layout = j['layout'];
        if (name is! String || layout is! Map<String, dynamic>) {
          await _send(req, _Reply(400, errorBody(Codes.badRequest, 'name and layout required')));
          return;
        }
        final m = shop.publishModule(name, layout);
        await _send(req, _Reply(200, okBody(<String, dynamic>{
          'name': m.name,
          'version': m.version,
          'checksum': m.checksum,
        })));
      case 'POST /__sell':
        // The store's side of a purchase, for an app that shows its paywall
        // without a real store (examples/news_app).
        final j = json();
        final productId = j['product_id'];
        if (productId is! String) {
          await _send(req, _Reply(400, errorBody(Codes.badRequest, 'product_id required')));
          return;
        }
        await _send(req, _Reply(200, okBody(<String, dynamic>{
          'token': billing.sell(
            productId,
            accountToken: j['account_token'] as String?,
            expiresAt: _serverNow.add(const Duration(days: 30)),
          ),
        })));
      case 'GET /__shop':
        await _send(req, _Reply(200, okBody(<String, dynamic>{
          ...shop.catalogJson(),
          'orders': shop.orders.values.map((o) => o.toJson()).toList(),
          'last_event_id': shop.lastEventId,
          'open_streams': _streams.length,
          // Closed shifts, oldest first: the id a deep link to a report needs.
          'closed_shifts': shop.shiftReports.keys.toList(),
        })));
      case 'POST /__telemetry':
        final j = json();
        final name = j['name'];
        if (name is! String || name.isEmpty) {
          await _send(req, _Reply(400, errorBody(Codes.badRequest, 'name required')));
          return;
        }
        _inc('analytics_events');
        analyticsEvents.add(<String, dynamic>{'name': name, 'parameters': j['parameters'] ?? const {}});
        if (analyticsEvents.length > 50) analyticsEvents.removeAt(0);
        await _send(req, _Reply(200, okBody(<String, dynamic>{'received': true})));
      case 'GET /__telemetry':
        await _send(req, _Reply(200, okBody(<String, dynamic>{'events': analyticsEvents})));
      case 'GET /__stats':
        await _send(req, _Reply(200, okBody(<String, dynamic>{
          ...stats,
          'idempotent_replays_total': idempotency.replays,
          'refresh_calls': auth.refreshCalls,
          'login_calls': auth.loginCalls,
          'token_epoch': auth.epoch,
          'txn_count': ledger.txns.length,
          'shop_orders': shop.orders.length,
          'open_streams': _streams.length,
        })));
      default:
        await _send(req, _Reply(404, errorBody(Codes.notFound, 'Unknown control endpoint')));
    }
  }

  // ── low level ─────────────────────────────────────────────────────────────

  Future<void> _send(HttpRequest req, _Reply reply) async {
    final res = req.response;
    res.statusCode = reply.status;
    res.headers
      ..contentType = ContentType.json
      ..date = _serverNow;
    reply.headers.forEach(res.headers.set);
    res.write(jsonEncode(reply.body));
    await res.close();
  }

  /// Closes the TCP connection without writing any HTTP response.
  Future<void> _kill(HttpRequest req, String why) async {
    _inc(why);
    final socket = await req.response.detachSocket(writeHeaders: false);
    socket.destroy();
  }
}

/// One open `text/event-stream` response.
class _EventStream {
  _EventStream(this.userId, this._res);

  final int userId;
  final HttpResponse _res;
  Timer? heartbeat;
  bool _closed = false;

  void send(ShopEvent e) =>
      write('id: ${e.id}\nevent: ${e.type}\ndata: ${jsonEncode(e.data)}\n\n');

  void write(String chunk) {
    if (_closed) return;
    try {
      _res.write(chunk);
    } on Object {
      _closed = true;
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    heartbeat?.cancel();
    try {
      await _res.close();
    } on Object {
      // Client already gone.
    }
  }
}
