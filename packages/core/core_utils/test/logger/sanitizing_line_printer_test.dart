import 'dart:convert';

import 'package:core_utils/logger/sanitized_logger.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

/// Regression (M11): PrettyDioLogger prints bodies one line at a time, so the
/// JSON-based redaction never saw a whole object and passwords, emails and
/// tokens went to the log in clear text.
void main() {
  final longToken = 'eyJ${'A' * 150}.secretTail${'B' * 40}';
  final longBearer = 'Bearer ${'C' * 120}headerTail';

  Future<List<String>> logRoundTrip() async {
    final lines = <String>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..interceptors.add(
        PrettyDioLogger(
          requestHeader: true,
          requestBody: true,
          logPrint: SanitizingLinePrinter(
            (o) => lines.add(o.toString()),
          ).call,
        ),
      )
      ..httpClientAdapter = _EchoAdapter({
        'access_token': longToken,
        'user': {
          'name': 'Alice',
          'address': {'street': '1 Secret Street', 'city': 'Hidden City'},
          'shipping_fee': 30000,
        },
        'status': 'ok',
      });
    await dio.post<dynamic>(
      '/login',
      data: {'username': 'alice', 'password': 'hunter2-secret', 'pin': 1234},
      options: Options(headers: {'Authorization': longBearer}),
    );
    return lines;
  }

  test('request and response secrets never reach the log', () async {
    final log = (await logRoundTrip()).join('\n');

    for (final secret in [
      'hunter2-secret',
      '1234',
      'secretTail',
      'AAAAAAAAAAAA',
      '1 Secret Street',
      'Hidden City',
      'headerTail',
      'CCCCCCCCCCCC',
    ]) {
      expect(log, isNot(contains(secret)), reason: 'leaked: $secret');
    }
  });

  test('ordinary fields stay readable', () async {
    final log = (await logRoundTrip()).join('\n');
    expect(log, contains('alice'));
    expect(log, contains('Alice'));
    expect(log, contains('30000'), reason: 'shipping_fee is not a PIN');
    expect(log, contains('"ok"'));
  });

  test('isSensitiveKey: short keys match whole words only (L1)', () {
    for (final key in ['pin', 'pinCode', 'new_pin', 'PIN', 'pins', 'otp']) {
      expect(SanitizedLogger.isSensitiveKey(key), isTrue, reason: key);
    }
    for (final key in ['shipping_fee', 'pinned', 'spinner', 'opinion']) {
      expect(SanitizedLogger.isSensitiveKey(key), isFalse, reason: key);
    }
    expect(SanitizedLogger.isSensitiveKey('telephone_number'), isTrue);
    expect(SanitizedLogger.isSensitiveKey('accessToken'), isTrue);
  });

  test('sanitize redacts a single PrettyDioLogger body line', () {
    expect(
      SanitizedLogger.sanitize('║     "password": "hunter2-secret",'),
      isNot(contains('hunter2-secret')),
    );
    expect(
      SanitizedLogger.sanitize('{email: a@b.c, name: Bob}'),
      allOf(isNot(contains('a@b.c')), contains('Bob')),
    );
    expect(
      SanitizedLogger.sanitize('{"pin": 1234, "status": "ok"}'),
      allOf(isNot(contains('1234')), contains('"status":"ok"')),
    );
  });
}

class _EchoAdapter implements HttpClientAdapter {
  _EchoAdapter(this.body);
  final Map<String, dynamic> body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      _encode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  static String _encode(Object o) => jsonEncode(o);

  @override
  void close({bool force = false}) {}
}
