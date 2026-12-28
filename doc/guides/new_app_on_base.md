# Build a new app on flutter_base

This guide takes a new product from an empty folder to a running app that
uses the base as a library: the app calls `runFlutterBase` with its own
`AppExtensions` and never edits `packages/`. That
keeps the base updatable: pulling a newer base does not conflict with the
app's code.

[`examples/blank_app`](../../examples/blank_app/README.md) uses most of the
settings below and is tested in CI, so copy from it when in doubt. Two small
products show whole shapes: [`examples/shop_app`](../../examples/shop_app/README.md)
(guests browse, sign in at the checkout) and
[`examples/news_app`](../../examples/news_app/README.md) (sign in with an
emailed code, paid articles).

## Where the app lives

Two ways, both keeping `packages/` untouched:

- **In its own repository** (recommended once a version is tagged): depend
  on the packages by tag. `dart run tools/consumer_deps.dart --ref
  flutter_base-v1.1.0 flutter_base_runtime` prints the `dependencies:` and
  `dependency_overrides:` blocks to paste; the overrides are required
  ([why](../processes/releasing_the_library.md#how-apps-get-the-packages)).
  Updating the base is changing the tag. Skip the workspace steps below
  (`resolution: workspace`, the root `workspace:` list).
- **Inside this workspace**, for example in `apps/my_app` of your fork, as
  below. Handy while you also change the base.

## 1. Create the app

From the repository root, after `bash tools/setup.sh`:

```sh
dart run tools/create_app.dart --name my_app --org com.example
cd apps/my_app && flutter run
```

This makes `apps/my_app` with its own configuration, theme and tests, adds it
to the workspace, and creates Android and iOS folders with what the base
needs. The app starts with sample data and no server.

What it changes in the native folders, if you set up your own:

| | Android | iOS |
|---|---|---|
| Versions | `compileSdk 37`, `minSdk 26`, core library desugaring | deployment target 15.6 in the project and the Podfile |
| Biometrics | `MainActivity` is a `FlutterFragmentActivity` | `NSFaceIDUsageDescription` |
| Screenshot protection | the channel in `MainActivity` | the channel in `SceneDelegate` |
| Background sync | | `BGTaskSchedulerPermittedIdentifiers`, `UIBackgroundModes` |
| Links only through `DeepLinkPolicy` | `flutter_deeplinking_enabled` false | `FlutterDeepLinkingEnabled` false |
| Tokens stay on the device | `allowBackup` false and `data_extraction_rules.xml` | (the base's Keychain options) |
| Permissions | `INTERNET`, `POST_NOTIFICATIONS` | |

Write your own reason in `NSFaceIDUsageDescription`: users see it.

An app in **another repository** starts with `flutter create`, then:

1. Paste its pubspec blocks from `dart run tools/consumer_deps.dart --ref
   <tag> flutter_base_runtime`. Copy all of them, `hooks:` included: pub reads
   that option from the app's own root pubspec only, and without it SQLite is
   built without encryption and the base refuses to open its database
   (`DatabaseEncryptionUnavailableException`).
2. From a clone of this repository: `dart run tools/create_app.dart --native
   /path/to/app` makes the native changes above.

Add `flutter_base_firebase`, `flutter_base_sentry`, `flutter_base_security` or
`flutter_base_local_notifications` (delivery notices without Firebase) to the
app's dependencies only if it uses them.

## 2. Give it its own configuration

`lib/my_app_environment.dart` implements `IEnvironment` and reads its values
from `--dart-define`, so the app does not share the base's `.env`. The flavor
it returns must agree with the build's `--flavor`: when one says production
and the other does not, the app shows an error screen instead of starting.
In `dev` the base answers from static sample data and never calls the server;
use `staging` to reach one (step 6).

## 3. Write its AppExtensions

Everything the app changes goes in one `AppExtensions`:

| The app wants | Field |
|---|---|
| Its configuration | `environment` |
| Its backend's response shape | `responseEnvelope`: `DataErrorEnvelope` (default, `{data, error}`) or `PlainEnvelope` (plain REST), or your own `ResponseEnvelope` |
| Its brand | `theme: (theme, base) => base.copyWith(...)`, `logo` |
| Its strings | `localizationsDelegates` |
| Its languages, one the base does not have included | `languages`; see [below](#another-language) |
| Its own home, tabs included | `homeRoutes`, one of them at `AppPageRoute.home`; see [below](#its-own-home-and-sign-in) |
| Its own sign-in | `authRoutes`, one of them at `AppPageRoute.login` |
| Something more on the base's sign-in page (a sign-up link) | `loginFooter` |
| To be used before signing in | `guestLocation`, where a guest starts |
| Pages open before sign-in | `openRoutes` |
| To keep small things on the device (a cart) | `storageKeys: [StorageKey.app('cart')]`, then `LocalStorage` |
| Words for its backend's error codes, or other words for the base's | `errorText: (code, locale) => ...` with `ApiCode('shop.001')` |
| Its features | `registerDependencies` and `routes` |
| Entries on the home page | `homeShortcuts` |
| A base service replaced (analytics, crash reporting, ...) | `overrideDependencies` |
| Its servers' certificates | `pinnedCertificates` |
| Hosts allowed to send server-driven UI | `sduiAllowedHosts` |
| Its settings in the background outbox sync | `backgroundSync`, a top-level `@pragma('vm:entry-point')` function that calls `runFlutterBaseBackgroundSync(input, extensions: ...)` |
| A wrapper around every page (a dev panel, say) | `appBuilder` |
| Crash reporting, analytics, push, device security | `integrations`: `FirebaseIntegration()`, `SentryIntegration()`, `SecurityIntegration()`, or your own `FlutterBaseIntegration` |
| Sign in with Google and Apple | `integrations`: `SocialLoginIntegration(...)` ([setup](../../packages/integrations/flutter_base_social_login/README.md)) |
| Selling a subscription | `integrations`: `PurchasesIntegration(...)`, and `purchasesRoutes` in `routes` ([setup](../../packages/integrations/flutter_base_purchases/README.md)) |
| Whether the user is asked before analytics and crash reports | `consentMode` (`askFirst` by default) and `extraConsentPurposes` ([consent guide](privacy_consent.md)) |

`lib/main.dart` is one line:

```dart
void main() => runFlutterBase(extensions: myAppExtensions);
```

## 4. Add features

Generate a feature package from the repository root:

```sh
dart run tools/create_feature.dart --name orders --app apps/my_app
```

This creates `packages/features/feature_orders` (data source, repository,
use case, cubit, page, route, tests and README), adds it to the workspace
and to `apps/my_app/pubspec.yaml`, runs code generation and prints the two
lines to add:

```dart
import 'package:feature_orders/feature_orders.dart';

AppExtensions(
  registerDependencies: registerOrdersFeature,
  routes: [...ordersRoutes],
)
```

With several features, register them in one function:

```dart
registerDependencies: (di) async {
  await registerOrdersFeature(di);
  await registerCatalogueFeature(di);
},
routes: [...ordersRoutes, ...catalogueRoutes],
```

`--template feature_simple` makes a page with a route and no data layer.
`--dir` puts the package elsewhere; `--no-gen` skips `pub get` and code
generation.

Code generation always runs over the whole workspace (`melos run gen`). Do not
pass `--build-filter` to build_runner or run it inside one package: in a pub
workspace that deletes the generated files of every other package.

## 5. Test it

Test the extensions the way `examples/blank_app/test` does: build the app
with `runFlutterBase`'s pieces and check each change (theme, strings, open
routes, overrides). Each generated feature brings its own tests; run them with
`flutter test` in the package or `melos run test:all`.

## 6. Run it on a device

With sample data: `flutter run`. Against the mock server on your machine:

```sh
(cd tools/mock_server && dart run bin/mock_server.dart --port 8787) &
adb reverse tcp:8787 tcp:8787     # Android only
cd apps/my_app
flutter run --dart-define=APP_ENV=staging
```

Sign in as `alice@example.com` / `password123`. For your own backend add
`--dart-define=APP_API_URL=https://...` and `--dart-define=APP_API_KEY=...`.
`tools/mock_server` serves the base's `{data, error}` shape, so against it use
the default envelope.

## 7. Before the first release

- Firebase: with `FirebaseIntegration`, add your own `google-services.json` and
  `GoogleService-Info.plist`. Without it the base uses no-op analytics, push
  and performance services and local feature flags.
- Crash reporting: add `SentryIntegration`, `FirebaseIntegration` (Crashlytics)
  or your own `FlutterBaseIntegration`; without one, uncaught errors are only
  logged.
- Device security: `SecurityIntegration` (freeRASP, with
  `--dart-define=ENABLE_RASP=true` and the `rasp*` environment values).
  Without it the base runs no root or jailbreak checks.
- Consent: with Firebase, turn its collection off in the native config
  ([consent guide](privacy_consent.md)); list what you collect in the App
  Store privacy details and the Play data safety form.
- Account deletion: the backend needs `DELETE /v1/account`
  ([contract](../architecture/account_deletion.md)), and Google Play also asks
  for a web page where users can request it.
- Google, Apple or a subscription: do one real sign-in with each and one real
  sandbox purchase, with a build from TestFlight and one from a Play testing
  track. The base tests them with fakes only. Purchases and the provider's
  user id belong in the App Store privacy details and the Play data safety
  form.
- Certificates: set `pinnedCertificates` for production hosts
  ([SSL rotation runbook](../processes/ssl_rotation_runbook.md)). Check them
  with `dart run tools/check_ssl_config.dart --release --app apps/my_app`.
- Privacy manifest: copy `apps/flutter_base_app/ios/Runner/PrivacyInfo.xcprivacy`
  into the Runner target and declare what your app really collects.
- Screenshots: release builds block them on every page. Set
  `screenProtection: false` if your users need them.
- Server-driven modules: production only shows modules signed with your key
  (`--dart-define=OTA_MODULE_PUBLIC_KEY=...`, `tools/deploy_ota_cdn.dart`).
- Signing and CI secrets: [Getting CI and releases running](../processes/ci_and_release_setup.md)
  and [App signing in CI](../processes/app_signing_ci.md).
- Request signing: the backend side of [per-session keys](../architecture/hmac_session_keys.md).
- Devices: what to try on real phones is in the
  [release process](../processes/release_process.md).

## Another language

```dart
AppExtensions(
  languages: [...Language.values, const Language(code: 'ar', name: 'العربية')],
  localizationsDelegates: [MyStrings.delegate, ArabicBaseStrings.delegate],
)
```

`MyStrings` is the app's own. The base's screens (sign-in, settings, errors)
are in English in a language the base does not have, until a delegate brings
them: `ArabicBaseStrings.delegate` is a `LocalizationsDelegate<AppLocalizations>`
that supports `ar` and loads a class extending the base's
`AppLocalizationsEn`, with the strings translated so far. The layout turns
round by itself for Arabic, Hebrew, Persian and Urdu. In the app's own widgets
use `EdgeInsetsDirectional`, `AlignmentDirectional` and
`PositionedDirectional`.

## Its own home and sign-in

```dart
AppExtensions(
  guestLocation: AppPageRoute.home,          // open without an account
  openRoutes: const ['/product/:id'],        // open to guests as well
  homeRoutes: [GoRoute(path: AppPageRoute.home, builder: ...)],
  authRoutes: [GoRoute(path: AppPageRoute.login, builder: ...)],
)
```

Every page that is not open sends a guest to `AppPageRoute.login`, and on to
that page once they are signed in. `push` the pages of a sign-in on top of the
login page rather than `go` to them, so that the page the guest wanted is
kept. An open page stays on screen when the session ends: follow
`AuthenticationCubit` for anything personal on it.

A sign-in or sign-up of your own calls your backend, then hands the answer to
the base:

```dart
final result = await di<ISessionStarter>().start(
  NewSession(userId: id, accessToken: access, refreshToken: refresh),
);
```

That stores the session, reads the profile (`GET /v1/users/{id}`, unless you pass
`user`) and lets the router move on. Do not call
`AuthenticationCubit.setAuthenticated` yourself.

A storage key is cleared when the session ends, unless made with
`keptAfterSignOut: true`. In memory, clear with
`SessionRepository.onSessionEnd`: `UnAuthenticationState` is also reported at
a start without a session.

## What still needs the base edited

The base's settings page (its rows and their order) and its consent sheet are
fixed. An app can mount a settings page of its own at another path. If you
find something else, open an issue: that is a missing extension point.
