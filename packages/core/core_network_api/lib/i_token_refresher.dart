import 'package:core_domain/domain/session_signing_key.dart';

/// The tokens a successful refresh returns.
///
/// [refreshToken] is null when the backend keeps the existing refresh token
/// (no rotation); the caller then leaves the stored one in place.
///
/// [signingKey] is the session's new request-signing key when the backend
/// issues one (see doc/architecture/hmac_session_keys.md). Null keeps the
/// stored key.
class TokenPair {
  const TokenPair({
    required this.accessToken,
    this.refreshToken,
    this.signingKey,
  });

  final String accessToken;
  final String? refreshToken;
  final SessionSigningKey? signingKey;
}

/// Interface for refreshing authentication tokens.
///
/// Following the Port-and-Adapter pattern, this lets the core network layer
/// request a token refresh without depending on the Auth feature, and keeps
/// the backend's response format (field names, envelope) in the feature that
/// owns that contract.
///
/// Error contract, which decides whether the user is logged out:
/// - Throw `UnauthorizedException` (core_error) when there is nothing to
///   refresh with, or the response has no usable access token. The session
///   is ended.
/// - Let a `DioException` with a 400, 401 or 403 response propagate when the
///   server rejects the refresh token. The session is ended.
/// - Anything else (no connection, timeout, 5xx, ...) is treated as
///   temporary: the session and stored tokens are kept, and the requests that
///   were waiting fail with a connection error the UI can retry.
abstract class ITokenRefresher {
  /// Exchanges the stored refresh token for new tokens.
  Future<TokenPair> refresh();
}
