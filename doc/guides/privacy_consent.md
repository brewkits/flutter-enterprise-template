# Analytics and crash-report consent

An app on flutter_base sends nothing off the device for analytics or crash
reporting until the user has allowed it. This guide says how that works and
what an app has to do.

## What the user sees

After the first real screen (login, home or a deep-linked page), the base
shows a sheet that names each kind of data the app's integrations send:

- **Usage statistics** (`ConsentPurpose.analytics`): Firebase Analytics,
  Firebase Performance, or the app's own analytics service.
- **Crash reports** (`ConsentPurpose.crashReports`): Crashlytics, Sentry.

"Don't allow" and "Allow all" are the same size, so saying no is as easy as
saying yes. "Choose for each" shows one switch per kind, all off. The sheet
cannot be dismissed without an answer, and it is shown once: the answer is
kept (`StorageKey.telemetryConsent`) and survives logout. The Settings page
has a Privacy section with the same switches, and a change applies at once.

On iOS, App Tracking Transparency is asked after the sheet, and only if the
user did not refuse usage statistics.

An app with no integrations that send data (such as `examples/blank_app`)
shows no sheet and no Privacy section.

## What happens before the answer

| Path | Before the answer | After "allow" | After "don't allow" |
|---|---|---|---|
| `IAnalyticsService` calls | dropped | sent | dropped |
| Uncaught errors to `recordError` | held (up to 20) | held ones sent, then live | held ones dropped |
| Crash-reporter log trees (breadcrumbs, non-fatals) | dropped | written | dropped |
| Firebase SDK's own collection (native crashes, automatic events, screen views, network traces) | off (native config) | on | off |
| Sentry SDK | not started | started | closed |

The background outbox sync reads the same stored answer before it reports
anything.

## What an app has to do

1. **Firebase:** turn collection off in the native config, so the very first
   launch sends nothing before the answer. `apps/flutter_base_app` has it:
   - `AndroidManifest.xml`, inside `<application>`:
     `firebase_crashlytics_collection_enabled`,
     `firebase_analytics_collection_enabled` and
     `firebase_performance_collection_enabled`, each `false`.
   - `Info.plist`: `FirebaseCrashlyticsCollectionEnabled`,
     `FIREBASE_ANALYTICS_COLLECTION_ENABLED` and
     `firebase_performance_collection_enabled`, each `false`.

   `FirebaseIntegration.applyConsent` turns each one on once allowed; the
   SDKs keep that setting across launches.
2. **Your own analytics service** (set in `overrideDependencies`): declare it,
   so the user is asked and the base wraps it:
   `AppExtensions(extraConsentPurposes: {ConsentPurpose.analytics})`.
3. **Your own integration:** return its purposes from `consentPurposes` and
   turn its SDK's own collection on or off in `applyConsent`.
4. **The privacy policy and store forms** (App Store privacy details, Google
   Play data safety) still need to list what is collected. The base cannot
   fill those in.

## Letting a user turn off a feature that syncs

The consent above is about analytics and crash reports. For your own data that
a user can switch off (a habit tracker, a location history), name the purpose
on each request and turn it off with the setting:

```dart
options: Options(extra: {
  'offline_write': true,
  OfflineWriteInterceptor.purposeExtra: 'habit-tracking',
});

await di<OutboxPurposes>().turnOff('habit-tracking');
```

After that nothing of it is sent, not even what was queued while offline. Save
your own setting first, and apply it again after each sign-in. Two things to
watch: requests queued without the purpose are still sent, and the removed ones
disappear from the outbox just like delivered ones, so mark your own unsent
records yourself. The other limits are in [ADR-025](../adr/025-turning-a-purpose-off.md).

## When not to ask

`AppExtensions(consentMode: ConsentMode.notRequired)` sends from the start
and shows nothing: for apps whose users agreed elsewhere, such as an internal
app covered by an employment contract. The app's owner answers for that
choice, not the base. Settings then shows no Privacy section.

## Tests

- `core_global_states/test/consent_cubit_test.dart`: storage, modes, a damaged
  value asking again.
- `flutter_base_runtime/test/privacy/consent_gating_test.dart`: held and
  dropped errors, gated log trees and analytics, the sheet's buttons.
- `flutter_base_runtime/test/bootstrap/startup_permissions_test.dart`: the
  sheet before ATT, and ATT skipped after a "no".
