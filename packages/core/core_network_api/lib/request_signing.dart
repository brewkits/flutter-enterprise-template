/// `RequestOptions.extra` key: when `true`, the request is signed with the
/// app key (HMAC v1) even if the session has a signing key.
///
/// The token refresh sets it: it has to work while the session key is being
/// replaced, and an expired key must not block getting a new one. See
/// doc/architecture/hmac_session_keys.md.
const String kSignWithAppKeyExtra = 'hmac.useAppKey';
