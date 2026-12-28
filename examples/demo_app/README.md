# flutter_base demo app

The base (`flutter_base_runtime`) with the example features added:

| Package | What it shows |
| --- | --- |
| `examples/packages/feature_pos` | **Quầy**, an offline till for pop-up stalls: sells with no network, charges exactly once, closes a shift and checks it against the server ([README](../packages/feature_pos/README.md)) |
| `examples/packages/feature_kitchen` | **Bếp**, the live kitchen board for Quầy over SSE ([README](../packages/feature_kitchen/README.md)) |
| `examples/packages/feature_cockpit` | **Buồng lái sự cố**, the resilience cockpit over every page, non-production builds only ([README](../packages/feature_cockpit/README.md)) |
| `examples/packages/feature_partner_demo` | A feature built by another team: its own data layer, DI module and routes, plugged in without touching the base |

Each feature keeps its own strings in its own ARB files (`lib/l10n/arb`,
English, Vietnamese and Japanese) and registers them through
`AppExtensions.localizationsDelegates`, so the base app's ARB files stay as
they are.

The base app does not depend on any of these. Everything they add is in
[`lib/demo_extensions.dart`](lib/demo_extensions.dart), passed to
`runFlutterBase` in [`lib/main.dart`](lib/main.dart).

## Run

From the repository root, after `melos bootstrap` and `melos run gen`:

```bash
cd examples/demo_app
flutter run
```

Its only integration is `flutter_base_local_notifications` (Quầy's
delivery notices), so it runs without Firebase, Sentry or freeRASP and
needs no configuration for them. iOS needs 15.0 or later.

Quầy, Bếp and the cockpit need `tools/mock_server` and the staging flavor;
the steps are in [Quầy's README](../packages/feature_pos/README.md#run-it-against-the-mock-server),
and a 3-minute walkthrough is in [`doc/quay/demo-script.md`](../../doc/quay/demo-script.md).

## On a simulator or emulator: the end-to-end tests

```bash
bash tools/test_on_device.sh <simulator or emulator id>
```

runs all of them, one after the other:

| Test | What it shows |
| --- | --- |
| `quay_on_device_test.dart` | Consent, sign-in, a sale, the analytics the user allowed |
| `accounts_test.dart` | Alice signs in with Google (a fake of its sheet), subscribes (a fake store) and sells; the server ends her session; Bob sees nothing of hers; back in, she finds everything |
| `tools/test_kill_and_relaunch.sh` | A sale made with no server, the process killed, the app started again: still signed in, the sale sent once |

`integration_test/quay_on_device_test.dart` runs the app on a real runtime
(the real plugins, the full interceptor chain with HMAC) against a mock
server it starts on the device itself, at `127.0.0.1:8787`. It answers the
consent sheet, signs in, sells at Quầy and checks the server's ledger and
the analytics the user allowed. Last run: iOS simulator (iPhone 16 Pro,
iOS 18.6) and Android emulator (Pixel 6 Pro, API 34), both passing.

```bash
# The build must point at 127.0.0.1:8787 (the test's server, on the device):
sed 's#10.0.2.2#127.0.0.1#' apps/flutter_base_app/environment/.env.mock > /tmp/.env.device
ENV_FILE=/tmp/.env.device bash tools/setup_env.sh
melos run gen   # delete packages/flutter_base_core/lib/constants/flavor.g.dart first if it does not rebuild

cd examples/demo_app
fvm flutter test integration_test -d <simulator or emulator id>
```

`tools/test_on_device.sh` starts each test from a clean install. By hand, do
the same (uninstall the app, and on iOS reboot the
simulator if a system dialog was left on screen): the consent sheet only
shows on a first start, and a leftover dialog keeps the app inactive, so
the start-up prompts wait.

## Add your own feature to an app built on the base

1. Create the feature package with its DI module and route list.
2. In your app's `main()`, call `runFlutterBase(extensions: AppExtensions(...))`
   with the module in `registerDependencies`, its routes in `routes`, and any
   home page entries in `homeShortcuts`.

The demo app does exactly this for its example features. For an overlay on
every page, pass `appBuilder` too (the cockpit does).
