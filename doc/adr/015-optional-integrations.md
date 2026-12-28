# ADR-015: Firebase, Sentry and device security as optional integrations

## Status

Accepted, 2026-12-23.

## Context

`runFlutterBase` lived in the reference app (`apps/flutter_base_app`), which
called Firebase, Crashlytics, Sentry and a jailbreak check directly, and
`flutter_base_core` depended on six Firebase packages, freeRASP, safe_device,
app_device_integrity and flutter_local_notifications. Every app built on the
base, and every feature package, carried those native plugins, whether or not
it used them.

## Decision

- `runFlutterBase`, `AppExtensions` and the app shell (router, DI, start-up)
  move to the library package `flutter_base_runtime`. `apps/flutter_base_app`
  keeps only its platform folders and a `main.dart` that adds integrations.
- `FlutterBaseIntegration` (in the runtime) is the hook for an optional
  service: initialize, log trees, DI registrations (before
  `overrideDependencies`), uncaught errors, Flutter errors, navigator
  observers, start-up finished, and the background isolate. An app lists them
  in `AppExtensions.integrations`.
- Three integration packages: `flutter_base_firebase` (Crashlytics,
  Analytics, Performance, Cloud Messaging with local notifications, Remote
  Config feature flags), `flutter_base_sentry`, and `flutter_base_security`
  (freeRASP only). Also: `flutter_base_local_notifications`,
  local notifications without Firebase, and since then
  `flutter_base_social_login` and `flutter_base_purchases` (ADR-023).
- Core keeps the interfaces and registers no-op or local defaults:
  `NoopAnalyticsService`, `NoopPerformanceService`,
  `NoopPushNotificationService`, `LogOutboxNoticeSink`,
  `LocalFeatureToggleService`, `NoDeviceChecksIntegrityService`.
- `melos run check:lean` (in CI) fails when `flutter_base_runtime` or
  `examples/blank_app` reaches one of those packages.

## Consequences

- An app without integrations builds with none of their plugins
  (`blank_app`: 262 packages in its dependency graph, the reference app 293).
- Imports change from `package:flutter_base_app/...` to
  `package:flutter_base_runtime/...`.
- Device checks run only with `SecurityIntegration` and
  `--dart-define=ENABLE_RASP=true`. safe_device, app_device_integrity and
  flutter_jailbreak_detection are gone, so the base no longer issues Play
  Integrity or App Attest tokens; an app that needs them writes its own
  `IAppIntegrityService`.
- The unused `IRemoteConfigService` and `FeatureFlagCubit` are removed;
  `IFeatureToggleService` is the one feature-flag API.
- A Phoenix rebirth re-runs DI registrations but not `initialize`.
