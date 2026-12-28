# Server-Driven UI and Feature Flags

This document describes where remote configuration and server-provided UI data fit in the app. It does not imply that arbitrary code can be downloaded or executed.

## Use cases

Feature flags can control supported behavior or rollout choices. Server-driven UI can select among widgets and actions already implemented by the client. Remote data should not bypass authorization or replace server-side business rules.

## Payload requirements

- Define a versioned schema and validate payloads before rendering.
- Provide a local fallback for missing, malformed, unsupported, or stale payloads.
- Allowlist component types and actions; reject unknown values safely.
- Avoid embedding credentials or sensitive user data in remotely served configuration.
- Make exposure and targeting decisions on trusted services when they affect access or entitlements.

## Operational considerations

Remote configuration changes can affect clients without an app release, so use staged rollouts, monitoring, and a rollback path. Keep payloads compatible with older supported app versions. Test offline behavior and empty states.

## Platform policy

Treat remote payloads as data. Do not use this mechanism to download executable code or evade app-store review. Review current platform rules before introducing a new delivery mechanism.

## References

- [`packages/core/core_network/lib/ota`](../../packages/core/core_network/lib/ota)
- [`packages/flutter_base_core/lib/services/feature_toggle_service.dart`](../../packages/flutter_base_core/lib/services/feature_toggle_service.dart)
