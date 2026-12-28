# ADR-010: Sign API requests with a per-session key

**Status:** Accepted (client and reference server); backend rollout pending
**Date:** 2026-12-20

## Context

Request signing (v1) derives its HMAC key from `xApiKey`, which is compiled
into the app, and the device id, which is sent with the request. Anyone with
the binary can produce valid signatures, so the server cannot rely on the
signature to say which session sent a request. Signatures also did not cover
the HTTP method, and nothing stopped the replay of a captured request inside
the timestamp window.

## Decision

The backend issues a random signing key with the tokens on login and on
every refresh, bound to that session. The client stores it in secure
storage, keeps it in `TokenCache` next to the access token (so every logout
path forgets it), and signs with it (v2): method, path, timestamp, a
per-request nonce, canonical query and canonical body, with
`X-Signature-Version: 2` and `X-Key-Id`. The token refresh, and any request
without a valid key, still uses v1. The full contract is in
`doc/architecture/hmac_session_keys.md`.

## Consequences

- No secret in the binary signs authenticated traffic once the backend
  rejects v1 on those routes.
- Replay inside the window is blocked by the nonce; the server has to store
  nonces for the window.
- The backend must issue, rotate, expire and revoke keys with the session.
  Until it issues keys, behaviour is unchanged.
- A lost or unreadable key costs one 401 and one refresh, not a logout.
- A compromised device can still read the key from memory; this is not app
  attestation.

## Alternatives considered

- **Keep v1, hide the key better (obfuscation, native code):** raises the
  effort, not the bar; the key is still the same in every install.
- **Device-bound asymmetric keys (Secure Enclave / StrongBox):** stronger,
  but needs a registration flow and per-platform code. Possible next step;
  the v2 header layout leaves room for it (`X-Signature-Version: 3`).
- **Sign with the access token:** the token is already sent in the request,
  so it adds nothing over TLS.
