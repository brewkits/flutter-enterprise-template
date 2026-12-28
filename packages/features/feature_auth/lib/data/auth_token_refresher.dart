import 'package:dio/dio.dart';
import 'package:feature_auth/data/models/refresh_token_request.dart';
import 'package:feature_auth/data/remote/auth_api_constants.dart';
import 'package:core_domain/domain/session_signing_key.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_error/unauthorized_exception.dart';
import 'package:core_network_api/base_remote_data_source.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_network_api/i_token_refresher.dart';
import 'package:core_network_api/request_signing.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// Implementation of token refresh logic for the Auth feature.
///
/// [RestClient] is NOT injected through the constructor to break the
/// circular dependency:
///   RestClient → RefreshTokenInterceptor → ITokenRefresher (this class)
///   → RestClient (circular)
///
/// Instead, [RestClient] is resolved lazily from GetIt on first use.
/// By that point the container is fully initialised and the singleton exists.
@LazySingleton(as: ITokenRefresher)
class AuthTokenRefresher implements ITokenRefresher {
  AuthTokenRefresher(this._localStorage);

  final LocalStorage _localStorage;

  // Lazy lookup — avoids a constructor circular dependency.
  IRestClient get _restClient => GetIt.instance<IRestClient>();

  @override
  Future<TokenPair> refresh() async {
    final refreshToken = await _localStorage.read<String>(
      StorageKey.userRefreshToken,
    );
    final userType = await _localStorage.read<String>(StorageKey.userType);

    if (refreshToken == null || userType == null) {
      throw UnauthorizedException();
    }

    final request = RefreshTokenRequest(
      refreshToken: refreshToken,
      userType: userType,
    );

    // The refresher runs inside RefreshTokenInterceptor, signs with the app
    // key and reads the raw token pair, so it uses the Dio directly.
    // ignore: no_direct_dio_in_feature
    final response = await _restClient.getDio().post<Map<String, dynamic>>(
      AuthApiConstants.refreshTokenPath,
      data: request.toJson(),
      options: Options(
        // The session key may be expired or about to be replaced.
        extra: const <String, dynamic>{kSignWithAppKeyExtra: true},
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    return parseTokens(response.data);
  }

  /// Reads the backend's refresh response: `{"data": {"access_token": ...,
  /// "refresh_token": ..., "signing_key_id": ..., "signing_key": ...}}`.
  /// This is the only place that knows that shape. The signing key fields
  /// are optional (doc/architecture/hmac_session_keys.md).
  ///
  /// Throws [UnauthorizedException] when there is no usable access token, so
  /// the network layer ends the session as the [ITokenRefresher] contract
  /// describes.
  static TokenPair parseTokens(Object? body) {
    // Through the app's ResponseEnvelope, as every other response (login
    // included) is read: assuming {data: ...} here made every refresh fail
    // with a backend that answers without it, signing the user out at each
    // token expiry.
    final data = BaseRemoteDataSource.defaultEnvelope.dataOf(body);
    final tokens = data is Map ? data : null;
    final accessToken = tokens?['access_token']?.toString();
    if (accessToken == null || accessToken.isEmpty) {
      throw UnauthorizedException();
    }
    final refreshToken = tokens?['refresh_token']?.toString();
    return TokenPair(
      accessToken: accessToken,
      refreshToken: (refreshToken?.isNotEmpty ?? false) ? refreshToken : null,
      signingKey: SessionSigningKey.fromTokenPayload(tokens),
    );
  }
}
