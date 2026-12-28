import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chaos/support/harness.dart';

class _Capture extends Interceptor {
  RequestOptions? last;
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    last = options;
    if (options.uri.host != Uri.parse(options.baseUrl).host) {
      handler.reject(DioException(requestOptions: options, error: 'not sent'));
      return;
    }
    handler.next(options);
  }
}

void main() {
  late ChaosHarness h;
  late _Capture cap;

  setUp(() async {
    h = await ChaosHarness.start();
    await h.login();
    cap = _Capture();
    h.dio.interceptors.add(cap);
  });
  tearDown(() async => h.dispose());

  test('requests to another host carry no token, API key or signature',
      () async {
    try {
      await h.dio.get<dynamic>('https://cdn.third-party.example/promo.json');
    } on DioException catch (_) {}
    final headers = cap.last!.headers;
    for (final name in [
      'Authorization',
      'X-Api-Key',
      'X-Signature',
      'X-Device-ID',
      'X-Device-Name',
    ]) {
      expect(headers.containsKey(name), isFalse, reason: name);
    }
  });

  test('API requests still carry them', () async {
    await h.dio.get<dynamic>('/v1/wallet/accounts');
    final headers = cap.last!.headers;
    expect(headers['Authorization'], startsWith('Bearer '));
    expect(headers['X-Api-Key'], isNotNull);
    expect(headers['X-Signature'], isNotNull);
  });

  test('a Content-Type set by the caller is kept; JSON stays the default',
      () async {
    try {
      await h.dio.post<dynamic>(
        '/v1/health',
        data: <String, dynamic>{'grant_type': 'refresh_token'},
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
    } on DioException catch (_) {}
    expect(cap.last!.contentType, Headers.formUrlEncodedContentType);

    await h.dio.get<dynamic>('/v1/wallet/accounts');
    expect(cap.last!.contentType, Headers.jsonContentType);
  });
}
