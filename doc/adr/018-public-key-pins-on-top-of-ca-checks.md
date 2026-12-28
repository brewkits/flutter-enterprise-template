# ADR-018: Public-key pins, checked on top of the normal certificate checks

**Status:** Accepted (December 2026). Refines ADR-007.

## Context

`PinnedHttpClientAdapter` gave the TLS client no trusted roots, so every
server certificate failed the platform check and reached
`badCertificateCallback`, which accepted it if the SHA-256 of the whole leaf
certificate was pinned. That had two problems:

- The pin **replaced** the platform checks. A pinned certificate that had
  expired, or was issued for another host, was still accepted.
- A certificate pin changes with every renewal. With 90-day certificates
  that is a forced app release four times a year, and a missed one locks
  every user out.

## Decision

- Each HTTPS connection is opened by the adapter
  (`HttpClient.connectionFactory`) with the platform's trusted roots. The
  handshake does the full chain, validity and host-name checks first.
- After it succeeds, and before the HTTP client writes anything, the leaf
  certificate is compared with the pins. A mismatch closes the socket and
  raises `SslPinningException`; nothing is sent.
- Pins are public-key pins, `sha256/<base64>` of the SubjectPublicKeyInfo
  (the OkHttp and Android network-security-config format). The older
  whole-certificate hex pins are still accepted so shipped pins and OTA
  lists keep working.
- Pinned connections ignore proxies.
- Apps pin the live key and an unused backup key
  ([runbook](../processes/ssl_rotation_runbook.md)).

## Consequences and limits

- Renewals that keep the key need no app release.
- Only the leaf certificate is visible to Dart's `SecureSocket`, so an
  intermediate or root CA key cannot be pinned. Pinning a CA key would need
  the native HTTP stacks (Cronet, URLSession) with their own pin
  configuration; not done here.
- A device whose clock is far off fails the validity check, as any unpinned
  app does.
- Not yet tried on devices: Android and iOS use their own trust stores for
  `SecurityContext.defaultContext`; device check D32 covers it.
