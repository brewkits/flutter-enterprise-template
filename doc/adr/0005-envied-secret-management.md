# ADR-0005: Generate typed build configuration with Envied

**Status:** Accepted
**Date:** 2026-04-09

## Context

The app and shared core need typed, flavor-specific configuration at build time. Real environment files must not be committed. Values compiled into a mobile app can be extracted and must not be treated as server-side secrets.

## Decision

Use `envied` to generate typed Dart configuration from a local `.env` file. The source schema is in `packages/flutter_base_core/lib/constants/flavor.dart`. Developers create local configuration from `apps/flutter_base_app/environment/.env.example` with `bash tools/setup_env.sh`; the script writes copies to the app and core environment directories.

Firebase client configuration is provided through the native platform configuration files or documented placeholders. These values are delivered to clients and are not authorization secrets. Backend access must be protected by server-side authentication, authorization, and Firebase security rules.

## Security considerations

- Do not commit real local environment files, signing keys, or server credentials.
- Envied obfuscation is not encryption and does not prevent extraction from an app package.
- Assume every value embedded in the client can become public. Restrict client keys at the service that accepts them.
- Put deploy-time secrets in the CI secret store and use them only in trusted build or release jobs.

## Consequences

- Configuration fields are available as generated, typed Dart values.
- Local builds need the generated environment file and code generation.
- Production builds must receive the correct configuration for their flavor.
- Rotating a client-embedded value may require a new app release, depending on how it is used.

## References

- [`flavor.dart`](../../packages/flutter_base_core/lib/constants/flavor.dart)
- [Environment example](../../apps/flutter_base_app/environment/.env.example)
- [Environment setup script](../../tools/setup_env.sh)
- [Security and privacy](../audits/security_and_privacy.md)
