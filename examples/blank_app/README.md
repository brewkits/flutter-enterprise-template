# blank_app: a new app on flutter_base

This app shows what a project built on the base can change without editing
anything in `apps/` or `packages/`. Everything it changes is in
[`lib/blank_extensions.dart`](lib/blank_extensions.dart), passed to
`runFlutterBase`.

| It changes | With |
|---|---|
| API URL, keys, flavor, app name | `environment: BlankEnvironment.new` (from `--dart-define`, not core's `.env`) |
| A plain REST backend (no `{data, error}` wrapper) | `responseEnvelope: PlainEnvelope()` |
| Brand colour | `theme: (theme, base) => base.copyWith(primaryColor: ...)` |
| Its own strings (en, vi) | `localizationsDelegates: [BlankStrings.delegate]` |
| A page open before sign-in | `openRoutes: ['/welcome']` |
| Analytics (its own, logged) | `overrideDependencies:` re-registers `IAnalyticsService` |
| No Firebase, Sentry or freeRASP | adds no `integrations`, so none of their packages are in its build (`melos run check:lean`) |
| Pages and a home entry | `routes:`, `homeShortcuts:` |
| Its settings in the background outbox sync | `backgroundSync: blankBackgroundSync` |

Its tests (`flutter test` here) check each of these.

## Run it

The folder has no `android/` or `ios/` yet. To run it on a device, add them
once with `flutter create --platforms=android,ios --org com.example .`, set
`minSdk = 26` in `android/app/build.gradle.kts` (needed by the background
sync plugin), then:

```sh
flutter run --dart-define=BLANK_API_URL=http://10.0.2.2:8080
```

`tools/mock_server` serves the base's `{data, error}` shape, so against it
leave `responseEnvelope` out.

Its own home, sign-in, storage keys and error texts are shown by
[`shop_app`](../shop_app/README.md) and [`news_app`](../news_app/README.md).
