import 'package:core_network/interceptor/dio_2_curl_interceptor.dart';
import 'package:core_utils/logger/sanitized_logger.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _Handler extends RequestInterceptorHandler {
  _Handler(this.onNext);

  final void Function() onNext;

  @override
  void next(RequestOptions requestOptions) => onNext();
}

void main() {
  group('header redaction', () {
    // The header names here are the ones the app actually sets:
    // HmacInterceptor writes X-Signature / X-Device-ID / X-Timestamp,
    // HeaderInterceptor writes X-Api-Key, RefreshTokenInterceptor writes
    // Authorization.
    RequestOptions optionsWith(Map<String, dynamic> headers) => RequestOptions(
      path: '/v1/orders',
      baseUrl: 'https://api.test',
      method: 'GET',
      headers: headers,
    );

    test(
      'redacts the HMAC signature and device id — the curl log used to print '
      'both verbatim because it filtered on "x-hmac-signature", a header no '
      'code sets',
      () {
        final curl = cURLRepresentation(
          optionsWith({
            'X-Signature': 'deadbeefsignature',
            'X-Device-ID': 'a1b2c3hasheddeviceid',
          }),
        );

        expect(curl, isNot(contains('deadbeefsignature')));
        expect(curl, isNot(contains('a1b2c3hasheddeviceid')));
        expect(curl, contains('[REDACTED]'));
      },
    );

    test('redacts Authorization and X-Api-Key', () {
      final curl = cURLRepresentation(
        optionsWith({
          'Authorization': 'Bearer supersecrettoken',
          'X-Api-Key': 'live_key_123',
        }),
      );

      expect(curl, isNot(contains('supersecrettoken')));
      expect(curl, isNot(contains('live_key_123')));
    });

    test('leaves non-sensitive headers readable', () {
      final curl = cURLRepresentation(
        optionsWith({'X-Platform': 'ios', 'X-App-Version': '1.2.3'}),
      );

      expect(curl, contains('ios'));
      expect(curl, contains('1.2.3'));
    });

    test('matches header names case-insensitively', () {
      final curl = cURLRepresentation(
        optionsWith({'x-signature': 'lowercasesig'}),
      );

      expect(curl, isNot(contains('lowercasesig')));
    });

    test(
      'dio2Curl and toCurlCmd redact too — all three renderers share '
      'SanitizedLogger.sensitiveHeaderKeys, which is the point: the two lists '
      'that existed before drifted apart',
      () {
        final opts = optionsWith({'X-Signature': 'sigvalue'});

        expect(dio2Curl(opts), isNot(contains('sigvalue')));
        expect(opts.toCurlCmd(), isNot(contains('sigvalue')));
      },
    );

    test('the canonical list covers every sensitive header the app sets', () {
      expect(
        SanitizedLogger.sensitiveHeaderKeys,
        containsAll(<String>[
          'authorization',
          'x-api-key',
          'x-signature',
          'x-device-id',
        ]),
      );
    });
  });

  test('secrets in a body or an address are never printed, in any form', () {
    const secrets = {'password': 'hunter2', 'otp': '918273'};
    RequestOptions post(Object? data, {String? contentType}) => RequestOptions(
      path: '/v1/auth/login?token=urltoken',
      baseUrl: 'https://api.test',
      method: 'POST',
      queryParameters: {'reset_token': 'querytoken', 'page': '2'},
      contentType: contentType,
      data: data,
    );
    final requests = [
      post({'user': 'alice', 'nested': [secrets]}),
      post('{"password":"hunter2"}'),
      post(FormData.fromMap(secrets)),
      post(secrets, contentType: Headers.formUrlEncodedContentType),
    ];
    for (final request in requests) {
      for (final curl in [cURLRepresentation(request), dio2Curl(request), request.toCurlCmd()]) {
        for (final secret in ['hunter2', '918273', 'urltoken', 'querytoken']) {
          expect(curl, isNot(contains(secret)));
        }
      }
    }
    expect(cURLRepresentation(requests.first), allOf(contains('alice'), contains('page=2')));
  });

  test('a body that cannot be printed does not stop the request', () {
    var sent = false;
    Dio2CurlInterceptor().onRequest(
      RequestOptions(path: '/', method: 'POST', data: Object()),
      _Handler(() => sent = true),
    );
    expect(sent, isTrue);
  });

  group('toCurlCmd query string', () {
    test(
      'joins with & when the path already has a query — plain concatenation '
      'turned ...?a=1 plus b=2 into ...?a=1b=2, corrupting the last parameter',
      () {
        final opts = RequestOptions(
          path: '/search?a=1',
          baseUrl: 'https://api.test',
          method: 'GET',
          queryParameters: {'b': '2'},
        );

        expect(opts.toCurlCmd(), contains('https://api.test/search?a=1&b=2'));
      },
    );

    test('starts the query with ? when the path has none', () {
      final opts = RequestOptions(
        path: '/search',
        baseUrl: 'https://api.test',
        method: 'GET',
        queryParameters: {'b': '2'},
      );

      expect(opts.toCurlCmd(), contains('https://api.test/search?b=2'));
    });

    test('omits the query entirely when there are no parameters', () {
      final opts = RequestOptions(
        path: '/search',
        baseUrl: 'https://api.test',
        method: 'GET',
      );

      expect(opts.toCurlCmd(), isNot(contains('?')));
    });
  });

  group('command shape', () {
    test('dio2Curl keeps an absolute path instead of prefixing baseUrl', () {
      final opts = RequestOptions(
        path: 'https://cdn.test/file.json',
        baseUrl: 'https://api.test',
        method: 'GET',
      );

      expect(dio2Curl(opts), contains("'https://cdn.test/file.json'"));
      expect(dio2Curl(opts), isNot(contains('api.testhttps')));
    });

    test('cURLRepresentation carries the method and url', () {
      final curl = cURLRepresentation(
        RequestOptions(
          path: '/v1/orders',
          baseUrl: 'https://api.test',
          method: 'POST',
          data: {'id': 1},
        ),
      );

      expect(curl, contains('-X POST'));
      expect(curl, contains('api.test/v1/orders'));
    });

    test('a POST body is included, a GET body is not', () {
      final post = cURLRepresentation(
        RequestOptions(
          path: '/v1/orders',
          baseUrl: 'https://api.test',
          method: 'POST',
          data: {'amount': 42},
        ),
      );
      final get = cURLRepresentation(
        RequestOptions(
          path: '/v1/orders',
          baseUrl: 'https://api.test',
          method: 'GET',
          data: {'amount': 42},
        ),
      );

      expect(post, contains('42'));
      expect(get, isNot(contains('-d ')));
    });

    test('Cookie is dropped from cURLRepresentation', () {
      final curl = cURLRepresentation(
        RequestOptions(
          path: '/v1/orders',
          baseUrl: 'https://api.test',
          method: 'GET',
          headers: {'Cookie': 'session=abc'},
        ),
      );

      expect(curl, isNot(contains('session=abc')));
    });
  });

  group('form helpers', () {
    test('extractFormUrlEncoded emits one --data-urlencode per field', () {
      final out = extractFormUrlEncoded({'a': 1, 'b': 'x'});

      expect(out, contains("--data-urlencode 'a=1'"));
      expect(out, contains("--data-urlencode 'b=x'"));
    });

    test('extractFormData renders fields and files', () {
      final form = FormData.fromMap({'note': 'hello'});
      final out = extractFormData(<String, dynamic>{}, form);

      expect(out, contains("-F 'note=hello'"));
    });

    test('extractFormData returns an empty string for empty form data', () {
      expect(extractFormData(<String, dynamic>{}, FormData()), isEmpty);
    });
  });
}
