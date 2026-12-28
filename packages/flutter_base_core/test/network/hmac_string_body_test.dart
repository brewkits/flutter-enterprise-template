import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chaos/support/harness.dart';

/// The signature contract (doc/architecture/hmac_session_keys.md) signs the
/// canonical form of any JSON body on the wire, however the app handed it
/// to Dio. A body already encoded to a String used to be signed as "" and
/// was rejected with a signature mismatch.
void main() {
  late ChaosHarness h;

  setUp(() async {
    h = await ChaosHarness.start();
    await h.login();
  });
  tearDown(() async => h.dispose());

  final transfer = <String, dynamic>{
    'from_account_id': 'acc_alice_usd',
    'to_account_id': 'acc_bob_usd',
    'amount_minor': 100,
  };

  test('a JSON body passed as a String is signed like the same body as a Map', () async {
    final response = await h.dio.post<dynamic>('/v1/transfers', data: jsonEncode(transfer));

    expect(response.statusCode, inInclusiveRange(200, 299));
    expect(h.committedTransfers, 1);
  });

  test('a Map body still signs as before', () async {
    final response = await h.dio.post<dynamic>('/v1/transfers', data: transfer);

    expect(response.statusCode, inInclusiveRange(200, 299));
  });

  test('a body that is not JSON signs as empty, as the contract says', () async {
    // The server rejects the content, not the signature.
    await expectLater(
      h.dio.post<dynamic>(
        '/v1/transfers',
        data: 'not json',
        options: Options(contentType: 'text/plain'),
      ),
      throwsA(
        isA<DioException>().having(
          (e) {
            final body = e.response?.data;
            final error = body is Map ? body['error'] : null;
            return error is Map ? error['code'] : null;
          },
          'error code',
          isNot(startsWith('sign.')),
        ),
      ),
    );
  });
}
