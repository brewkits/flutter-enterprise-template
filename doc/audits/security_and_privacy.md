# Security and Privacy

This document describes security controls present in the repository and their limits. It is not a security certification or a substitute for an application-specific threat model.

## Logging

Use the shared logging and networking clients. Sanitization covers known sensitive keys and token-like values, but it cannot identify every private value in arbitrary strings. Do not log credentials, request bodies containing personal data, or secrets. Review new log paths and add tests for any new sensitive fields.

## Local storage

Store authentication tokens in the secure-storage abstraction. Use ordinary preferences only for non-sensitive settings. Platform storage behavior depends on the operating system and plugin configuration; do not assume that all user data is encrypted merely because a secure-storage plugin is present.

## Network transport

Use HTTPS for production endpoints. Certificate pinning is configured in the networking layer for selected flavors; verify the current pin configuration and rotation procedure before changing production domains. Pinning can make an app unable to connect after certificate rotation if the app is not updated in time.

## Build-time configuration

`envied` generates Dart constants from environment files. Obfuscation raises the effort required to inspect values in a compiled app; it does not keep a value secret from someone who can inspect the app. Never place server credentials, private signing keys, or other secrets in a mobile app or its `.env` files. Treat API keys embedded in a client as public and restrict them on the service side.

Start from `apps/flutter_base_app/environment/.env.example` and run `bash tools/setup_env.sh` to create local configuration. Keep real environment files out of Git. Firebase client configuration is bundled with the app and is not an access-control secret; protect backend data with server-side rules and authorization.

## Firebase configuration

Firebase is used only by apps that add `FirebaseIntegration` (`packages/integrations/flutter_base_firebase`); the base itself has no Firebase dependency. Use the example configuration files for local builds. Supply project-specific Firebase configuration through the documented setup script or CI configuration. Keep production and non-production projects separate where the product requires data isolation. Confirm the selected project and build flavor before distributing an app.

## Device security

Root, jailbreak, hooking and tampering checks come from freeRASP in `SecurityIntegration` (`packages/integrations/flutter_base_security`), started with `--dart-define=ENABLE_RASP=true`. Without that integration the base runs no device checks and `IAppIntegrityService` reports the device as safe. freeRASP issues no attestation tokens, so `generateAttestationToken` returns null.

## Review checklist

- Check new logs for credentials and personal data.
- Keep production secrets on trusted servers or in controlled CI signing systems.
- Restrict client API keys by service, application identifier, and environment where supported.
- Review storage, backup, retention, and deletion behavior for the data the app handles.
- Rotate compromised credentials and certificate pins through a tested release plan.
- Record security-sensitive design changes as an ADR and verify the implementation in code.
