# Request signing with per-session keys (HMAC v2)

This is the contract between the app and the backend for signing API
requests. The client side is in
`packages/core/core_network/lib/interceptor/hmac_interceptor.dart`;
a reference server is in `tools/mock_server` (`HmacVerifier.verifyV2`,
`AuthService`). Both are covered by tests that sign independently of the
code under test.

## Why

The original signature (v1) uses `xApiKey + X-Device-ID` as the HMAC key.
`xApiKey` ships inside every app binary and the device id is sent in the
request, so anyone who extracts the binary can sign arbitrary requests. v1
detects tampering in transit and stale timestamps; it does not tell the
server that the request came from the session it claims.

v2 signs with a random key that the backend issues per session, over TLS,
after login. It is not in the binary, it is stored only in secure storage,
and it stops working when the session ends or its refresh family is revoked.

## What the backend must do

### 1. Issue a key on login and on every refresh

Add three fields next to the tokens in the `data` object of
`POST /v1/auth/login` and `POST /v1/auth/token/refresh`:

| Field | Type | Meaning |
|---|---|---|
| `signing_key_id` | string | Opaque id. The client sends it back as `X-Key-Id`. |
| `signing_key` | string | 32 random bytes (CSPRNG), base64url without padding. The client also accepts standard base64. At least 16 bytes. |
| `signing_key_expires_at` | integer or string | Optional. Epoch **seconds**, or ISO 8601. The client stops using the key 30 s before it. |

Rules:
- Bind the key to the session: the user id and the refresh-token family (or
  whatever the backend calls one login).
- Store the key encrypted at rest; it is a secret, like a password hash
  input. Never log it.
- A refresh issues a new key. Keep the previous key valid until its own
  expiry (or for a short grace, e.g. 60 s), because requests signed just
  before the refresh are still in flight.
- When a refresh family is revoked (refresh-token reuse, logout, password
  change), all keys of that family stop working at once.
- A backend that does not send these fields keeps every client on v1. Old
  clients ignore the fields. Both directions are safe to roll out.

### 2. Verify v2 requests

A v2 request carries:

| Header | Value |
|---|---|
| `X-Signature-Version` | `2` |
| `X-Key-Id` | `signing_key_id` |
| `X-Timestamp` | epoch milliseconds (the client corrects its clock from the `Date` header, see ADR-004) |
| `X-Nonce` | random UUID v4, new for every request (a retry gets a new one) |
| `X-Signature` | lowercase hex `HMAC-SHA256(key bytes, string-to-sign)` |
| `X-Device-ID` | unchanged from v1, informational |

String-to-sign: seven parts joined by `\n` (LF), no trailing newline:

```text
FB-HMAC-SHA256-V2
<HTTP method, upper case>
<URI path as received, percent-encoding kept, no query>
<X-Timestamp>
<X-Nonce>
<canonical query>
<canonical body>
```

- **Canonical query:** empty string when the URL has no query. Otherwise
  decode the query string into name -> list of values, sort the names, and
  JSON-encode an object where a name with one value maps to that string and
  a repeated name maps to the sorted list of its strings. Every value is a
  string. Example: `?tag=b&page=1&tag=a` -> `{"page":"1","tag":["a","b"]}`.
- **Canonical body:** the same as v1. Empty string for no body or a body that
  is not JSON. For a JSON object or array: recursively sort object keys,
  turn whole-number doubles into integers (`10.0` -> `10`), sort lists whose
  items are all strings or numbers, then JSON-encode without spaces. For
  multipart bodies, the signed object holds the form fields plus, per file,
  `__file_<field>[<i>]_name`, `_size` and `_mime`; `X-File-Checksum` carries
  a hash of the same metadata. See `HmacVerifier.canonicalBody` for a
  reference implementation.

Checks, in this order:
1. `X-Key-Id` names a key that exists, is not expired and whose family is not
   revoked. Otherwise `401 sign.003`.
2. `X-Timestamp` is within ±5 minutes of server time. Otherwise `401 sign.002`.
3. The signature matches, compared in constant time. Otherwise `401 sign.001`.
4. The nonce was not seen within the timestamp window (keep nonces for at
   least twice the window, e.g. in Redis with a TTL). Otherwise
   `401 sign.004`. Record the nonce only after the signature checked out,
   so a forged request can't burn a real nonce.
5. On authenticated routes, the key belongs to the session of the bearer
   token (same user and family). Otherwise `401 sign.006`.

### 3. Decide when v1 is still allowed

The client signs with v1 when it has no key (before login, or the backend
issued none), when its key expired, and always for
`POST /v1/auth/token/refresh` (the refresh has to work while the key is
being replaced). So:
- Login and refresh must keep accepting v1.
- Authenticated routes can reject v1 with `401 sign.005` once every
  supported app version sends v2. Until then accept both and watch the
  share of v1 traffic. The mock server's `requireSessionSignature` switches
  between the two behaviours.

A `401` on an authenticated route makes the client refresh once, which also
fetches a new key, and retry. So a client that lost its key (for example an
unreadable keychain) recovers without a logout, as long as the refresh
succeeds.

## Rollout

1. Backend issues keys (step 1) and accepts v2 next to v1. No app change
   is needed for this to be safe.
2. Ship the app version with this client. Measure v2 share per app version.
3. When old versions are below the support threshold, reject v1 on
   authenticated routes.
4. **Retire v1.** Ship the app with `AppExtensions(appKeySigning: false)`:
   requests without a usable session key (login, token refresh, a request
   just after a key expired) then go **unsigned** instead of being signed with
   the key compiled into the app. Once old versions are gone, the backend
   refuses v1 everywhere: authenticated routes require v2 (`401 sign.005`),
   and login and refresh accept unsigned requests (they are protected by TLS,
   pinning and their own credentials). The `xApiKey` in the app then signs
   nothing. The mock server's `appKeySignatureRetired`
   (`--retire-app-key`) behaves this way.

   The backend has to accept unsigned login and refresh **before** that app
   version ships; otherwise its users cannot sign in.

## What this still does not do

- It does not prove the app is genuine: a rooted device can read the key
  from a running app. Use App Attest / Play Integrity for that (see
  `AppIntegrityService`).
- The key protects requests, not responses. TLS (with pinning) does that.
- Until v1 is retired (rollout step 4), v1 for login and refresh stays as
  strong as v1 is today.

## Error codes

| Code | Meaning |
|---|---|
| `sign.001` | Signature mismatch or missing signature headers |
| `sign.002` | Timestamp missing, malformed or outside the window |
| `sign.003` | Unknown, expired or revoked signing key |
| `sign.004` | Nonce already used |
| `sign.005` | Session signature (v2) required on this route |
| `sign.006` | Signing key belongs to another session |
