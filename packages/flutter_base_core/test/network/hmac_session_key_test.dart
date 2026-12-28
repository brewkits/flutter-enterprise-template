import 'dart:convert';

import 'package:core_domain/domain/session_signing_key.dart';
import 'package:core_network_api/request_signing.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:get_it/get_it.dart';
import 'package:flutter_base_core/network/interceptor/hmac_interceptor.dart';
import 'package:flutter_base_core/network/token_cache.dart';
import 'package:flutter_base_core/storage/local_storage/local_storage.dart';
import 'package:flutter_base_core/storage/local_storage/storage_key.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

final GetIt di = GetIt.instance;

class _Handler extends Mock implements RequestInterceptorHandler {}

class _Storage extends Mock implements LocalStorage {}

/// Re-computes the v2 signature independently of the interceptor.
String _expectedV2(
  List<int> secret,
  RequestOptions o, {
  required String query,
  required String body,
}) {
  final message = [
    'FB-HMAC-SHA256-V2',
    o.method.toUpperCase(),
    o.uri.path,
    o.headers['X-Timestamp'] as String,
    o.headers['X-Nonce'] as String,
    query,
    body,
  ].join('\n');
  return Hmac(sha256, secret).convert(utf8.encode(message)).toString();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('flutter_udid'),
        (call) async => 'fake_udid',
      );

  final secret = List<int>.generate(32, (i) => 255 - i);
  final now = DateTime.utc(2027, 1, 1, 12);
  late TokenCache cache;
  late _Handler handler;
  late int loads;
  SessionSigningKey? stored;

  HmacInterceptor build() => HmacInterceptor(
        tokenCache: cache,
        clock: () => now,
        signingKeyLoader: () async {
          loads++;
          return stored;
        },
      );

  setUpAll(() {
    environment = Environment();
    registerFallbackValue(StorageKey.userAccessToken);
    final storage = _Storage();
    when(() => storage.read<String>(any())).thenAnswer((_) async => null);
    when(() => storage.write<String>(any(), any())).thenAnswer((_) async {});
    di.registerSingleton<LocalStorage>(storage);
  });

  setUp(() {
    cache = TokenCache();
    handler = _Handler();
    loads = 0;
    stored = SessionSigningKey(id: 'sk_1', secret: secret);
    HmacInterceptor.resetServerOffset();
  });

  test('with a session key: v2 headers and a signature over method, path, '
      'nonce, query and body', () async {
    final options = RequestOptions(
      method: 'POST',
      path: '/v1/transfers',
      queryParameters: <String, dynamic>{'b': 2, 'a': 'x'},
      data: <String, dynamic>{'z': 1, 'amount': 10.0},
    );

    await build().onRequest(options, handler);

    expect(options.headers['X-Signature-Version'], '2');
    expect(options.headers['X-Key-Id'], 'sk_1');
    expect(options.headers['X-Nonce'], isNotEmpty);
    expect(options.headers['X-Timestamp'], '${now.millisecondsSinceEpoch}');
    expect(
      options.headers['X-Signature'],
      _expectedV2(
        secret,
        options,
        query: '{"a":"x","b":"2"}',
        body: '{"amount":10,"z":1}',
      ),
    );
    verify(() => handler.next(options)).called(1);
  });

  test('each request gets a fresh nonce', () async {
    final i = build();
    final a = RequestOptions(path: '/v1/cards');
    final b = RequestOptions(path: '/v1/cards');
    await i.onRequest(a, handler);
    await i.onRequest(b, handler);
    expect(a.headers['X-Nonce'], isNot(b.headers['X-Nonce']));
    expect(loads, 1, reason: 'the key is read from storage once');
  });

  test('a query written into the path is signed as part of the URL', () async {
    final options = RequestOptions(path: '/v1/promotions?page=1&tag=b&tag=a');
    await build().onRequest(options, handler);
    expect(
      options.headers['X-Signature'],
      _expectedV2(
        secret,
        options,
        query: '{"page":"1","tag":["a","b"]}',
        body: '',
      ),
    );
  });

  test('no session key: app-key (v1) signature, no v2 headers', () async {
    stored = null;
    final options = RequestOptions(path: '/v1/cards');
    await build().onRequest(options, handler);
    expect(options.headers['X-Signature'], isNotEmpty);
    expect(options.headers.containsKey('X-Signature-Version'), isFalse);
    expect(options.headers.containsKey('X-Key-Id'), isFalse);
  });

  group('with the app key retired (appKeySigning false)', () {
    setUp(() => HmacInterceptor.appKeySigning = false);
    tearDown(() => HmacInterceptor.appKeySigning = true);

    test('a request with a session key is still signed with it', () async {
      final options = RequestOptions(path: '/v1/cards');
      await build().onRequest(options, handler);
      expect(options.headers['X-Signature-Version'], '2');
      expect(options.headers['X-Signature'], isNotEmpty);
    });

    test('a request without one goes unsigned, never with the app key', () async {
      stored = null;
      final options = RequestOptions(
        path: '/v1/auth/login',
        headers: <String, dynamic>{'X-Signature': 'stale', 'X-Key-Id': 'old'},
      );
      await build().onRequest(options, handler);
      expect(options.headers.containsKey('X-Signature'), isFalse);
      expect(options.headers.containsKey('X-Timestamp'), isFalse);
      expect(options.headers.containsKey('X-Key-Id'), isFalse);
      expect(options.headers['X-Device-ID'], isNotEmpty);
    });

    test('the refresh goes unsigned', () async {
      final options = RequestOptions(
        path: '/v1/auth/token/refresh',
        extra: <String, dynamic>{kSignWithAppKeyExtra: true},
      );
      await build().onRequest(options, handler);
      expect(options.headers.containsKey('X-Signature'), isFalse);
    });
  });

  test('the refresh flag forces v1 and clears v2 headers of a retry', () async {
    final options = RequestOptions(
      path: '/v1/auth/token/refresh',
      extra: <String, dynamic>{kSignWithAppKeyExtra: true},
      headers: <String, dynamic>{'X-Signature-Version': '2', 'X-Key-Id': 'old'},
    );
    await build().onRequest(options, handler);
    expect(options.headers.containsKey('X-Signature-Version'), isFalse);
    expect(options.headers.containsKey('X-Key-Id'), isFalse);
    expect(options.headers['X-Signature'], isNotEmpty);
  });

  test('an expired key falls back to v1', () async {
    stored = SessionSigningKey(
      id: 'sk_old',
      secret: secret,
      expiresAt: now.add(const Duration(seconds: 10)),
    );
    final options = RequestOptions(path: '/v1/cards');
    await build().onRequest(options, handler);
    expect(options.headers.containsKey('X-Key-Id'), isFalse);
  });

  test('an unreadable key store falls back to v1 instead of failing', () async {
    final i = HmacInterceptor(
      tokenCache: cache,
      clock: () => now,
      signingKeyLoader: () async =>
          throw PlatformException(code: 'keychain_locked'),
    );
    final options = RequestOptions(path: '/v1/cards');
    await i.onRequest(options, handler);
    expect(options.headers.containsKey('X-Key-Id'), isFalse);
    verify(() => handler.next(options)).called(1);
  });

  test('after logout (invalidate) a new login key is picked up', () async {
    final i = build();
    await i.onRequest(RequestOptions(path: '/v1/cards'), handler);
    cache.invalidate();
    // Until the next login, the ended session's key is not reloaded.
    final between = RequestOptions(path: '/v1/cards');
    await i.onRequest(between, handler);
    expect(between.headers['X-Key-Id'], isNull);

    // A login hands its token to the cache (as loginAndGetProfile does),
    // which starts the next session.
    stored = SessionSigningKey(id: 'sk_2', secret: secret);
    cache.set('access_2');
    final options = RequestOptions(path: '/v1/cards');
    await i.onRequest(options, handler);
    expect(options.headers['X-Key-Id'], 'sk_2');
  });

  test('canonicalUriQuery and buildV2Message', () {
    expect(HmacInterceptor.canonicalUriQuery(Uri.parse('/x')), '');
    expect(
      HmacInterceptor.canonicalUriQuery(Uri.parse('/x?b=2&a=1&a=0')),
      '{"a":["0","1"],"b":"2"}',
    );
    expect(
      HmacInterceptor.buildV2Message(
        method: 'get',
        path: '/p',
        timestamp: '1',
        nonce: 'n',
        query: '',
        body: '',
      ),
      'FB-HMAC-SHA256-V2\nGET\n/p\n1\nn\n\n',
    );
  });
}
