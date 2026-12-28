import 'dart:convert';

import 'package:core_error/unauthorized_exception.dart';
import 'package:feature_auth/data/auth_token_refresher.dart';
import 'package:core_network_api/base_remote_data_source.dart';
import 'package:core_network_api/response_envelope.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthTokenRefresher.parseTokens —', () {
    test('reads both tokens from the data envelope', () {
      final tokens = AuthTokenRefresher.parseTokens(<String, dynamic>{
        'data': <String, dynamic>{
          'access_token': 'access',
          'refresh_token': 'refresh',
        },
      });

      expect(tokens.accessToken, 'access');
      expect(tokens.refreshToken, 'refresh');
    });

    // Login reads its tokens through the app's ResponseEnvelope; the refresh
    // assumed {data: ...}, so with a backend that answers without it every
    // refresh failed and the user was signed out at each token expiry.
    test('reads the tokens through the envelope the app configured', () {
      final previous = BaseRemoteDataSource.defaultEnvelope;
      addTearDown(() => BaseRemoteDataSource.defaultEnvelope = previous);
      BaseRemoteDataSource.defaultEnvelope = const PlainEnvelope();

      final tokens = AuthTokenRefresher.parseTokens(<String, dynamic>{
        'access_token': 'access',
        'refresh_token': 'refresh',
      });

      expect(tokens.accessToken, 'access');
      expect(tokens.refreshToken, 'refresh');
    });

    test('an absent or empty refresh token means "keep the stored one"', () {
      final withoutRefresh = AuthTokenRefresher.parseTokens(<String, dynamic>{
        'data': <String, dynamic>{'access_token': 'access'},
      });
      final emptyRefresh = AuthTokenRefresher.parseTokens(<String, dynamic>{
        'data': <String, dynamic>{
          'access_token': 'access',
          'refresh_token': '',
        },
      });

      expect(withoutRefresh.refreshToken, isNull);
      expect(emptyRefresh.refreshToken, isNull);
    });

    test('no usable access token throws UnauthorizedException', () {
      for (final body in <Object?>[
        null,
        'not json',
        <String, dynamic>{},
        <String, dynamic>{'data': null},
        <String, dynamic>{
          'data': <String, dynamic>{'access_token': ''},
        },
      ]) {
        expect(
          () => AuthTokenRefresher.parseTokens(body),
          throwsA(isA<UnauthorizedException>()),
          reason: 'body: $body',
        );
      }
    });
  });

  test('AuthTokenRefresher.parseTokens — reads the session signing key', () {
    final key = List<int>.generate(32, (i) => i * 3 % 256);
    final tokens = AuthTokenRefresher.parseTokens(<String, dynamic>{
      'data': <String, dynamic>{
        'access_token': 'access',
        'refresh_token': 'refresh',
        'signing_key_id': 'sk_1',
        'signing_key': base64Url.encode(key),
      },
    });
    expect(tokens.signingKey?.id, 'sk_1');
    expect(tokens.signingKey?.secret, key);

    final none = AuthTokenRefresher.parseTokens(<String, dynamic>{
      'data': <String, dynamic>{'access_token': 'access'},
    });
    expect(none.signingKey, isNull);
  });
}
