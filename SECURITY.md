# Security policy

## Reporting a vulnerability

Please **do not** open a public issue for a security problem. Report it
privately through GitHub: on this repository, open **Security → Report a
vulnerability** (private vulnerability reporting). Include:

- the affected package and version (or commit),
- what an attacker can do, and the steps or code to reproduce it,
- any suggested fix.

You will get an acknowledgement, and the fix is released as a patch version
with the reporter credited, unless you prefer otherwise.

## Supported versions

Fixes go to the latest minor version of the packages. A release is never
re-tagged: a fix ships as a new patch version with its own release tree
([releasing the library](doc/processes/releasing_the_library.md)).

## What the base takes care of, and what an app must do

The [self-review against OWASP MASVS](doc/audits/masvs_self_review.md) says
what is covered, what an app must finish, and what is open.

The base gives you these:

- Certificate pinning: public-key pins checked on top of the normal
  certificate checks (ADR-018).
- Request signing with per-session keys (ADR-010,
  [backend contract](doc/architecture/hmac_session_keys.md)).
- Sessions that end everywhere at once (ADR-019).
- An encrypted local database.
- Consent before analytics and crash reports (ADR-017).
- Redaction of known sensitive fields in logs.

An app built on it must:

- Add real certificate pins before release. `RestClient` blocks all traffic
  while `SslConfig` is empty (`melos run check:ssl`).
- Implement the backend side of the contract: per-session signing keys, and
  revoking a session on `POST /v1/auth/logout` (`tools/mock_server/openapi.yaml`).
- Never commit credentials, `.env.*` files, `google-services.json`,
  keystores or tokens. CI and the pre-commit hook scan for secrets.
