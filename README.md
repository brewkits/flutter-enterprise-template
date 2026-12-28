<div align="center">

# Flutter Enterprise Template

**A modular Flutter foundation for commercial Android and iOS apps**

[![CI](https://github.com/brewkits/flutter-enterprise-template/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/brewkits/flutter-enterprise-template/actions/workflows/ci.yml)
[![Release](https://img.shields.io/badge/Release-1.1.0-2563EB?style=flat-square)](https://github.com/brewkits/flutter-enterprise-template/releases)
[![Flutter](https://img.shields.io/badge/Flutter-3.44.9-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Platforms](https://img.shields.io/badge/Platforms-Android%208.0%2B%20%7C%20iOS%2015.6%2B-1F2937?style=flat-square)](#compatibility)
[![License](https://img.shields.io/badge/License-Apache%202.0-2563EB?style=flat-square)](LICENSE)

[Capabilities](#capabilities) &nbsp;·&nbsp; [Architecture](#architecture) &nbsp;·&nbsp; [Quick start](#quick-start) &nbsp;·&nbsp; [Build your app](#build-your-app) &nbsp;·&nbsp; [Quality](#quality-gates) &nbsp;·&nbsp; [Security](#security) &nbsp;·&nbsp; [Limitations](#known-limitations)

</div>

---

## Overview

Flutter Enterprise Template (packages: `flutter_base`) is for teams building
products that handle accounts, money and unreliable networks: retail,
subscriptions, field operations, media.

Your app is a package of its own. It passes its pages, brand, sign-in and
backend to `runFlutterBase` and does not edit the base, so you can take new
versions of the base without merging them into your product.

It is more than a prototype needs. For a few screens on a hosted backend,
start with something smaller.

## Capabilities

| Area | Included |
|---|---|
| **Identity** | Password, biometric, Google and Apple sign-in, or your own flow; guest mode; token refresh without races; one consistent end of a session; account deletion |
| **Offline** | Writes wait in an encrypted database and are sent in order, once, and only for the account that made them |
| **Payments** | Subscriptions through the App Store and Google Play, granted only after your backend confirms the purchase |
| **Security** | TLS pinning, signed requests, encrypted storage, screenshot protection, optional root and jailbreak detection |
| **Privacy** | Consent before analytics and crash reports |
| **Experience** | Light and dark themes, right-to-left layouts, tablets; English, Japanese and Vietnamese, and any language you add |
| **Delivery** | Server-driven modules, feature flags, forced updates |
| **Tooling** | Generators for apps and features, a fault-injecting mock server, automated architecture and API checks |

## Architecture

```mermaid
graph TD
    App[Your app] --> Runtime[flutter_base_runtime]
    App --> YourFeatures[Your feature packages]
    App -.optional.-> Integrations[Integrations]
    Runtime --> Features[Base features: auth, home, settings, splash]
    YourFeatures --> Shared
    Features --> Shared[flutter_base_core, flutter_base_ui]
    Shared --> Core[Core: network, storage, domain, errors, states]
```

| Path | Responsibility |
|---|---|
| `packages/core/` | HTTP client, encrypted database, domain types, errors and session states |
| `packages/flutter_base_core/` | Services, localization, server-driven modules |
| `packages/flutter_base_ui/` | Design system: theme tokens and components |
| `packages/flutter_base_runtime/` | Start-up, routing and the extension points of an app |
| `packages/features/` | Sign-in, home, settings and splash, each with `data`, `domain` and `presentation` layers |
| `packages/integrations/` | Firebase, Sentry, freeRASP, local notifications, social login, purchases |
| `apps/flutter_base_app/` | Reference app |
| `examples/` | Example products |
| `tools/` | Generators, checks and the mock server |

- **Dependencies point downwards only.** CI refuses a change that breaks this.
- **Integrations are opt-in.** An app that does not add one does not ship its
  plugins.
- **Decisions are recorded.** See the
  [architecture decision records](doc/adr/README.md) and the
  [architecture overview](doc/architecture/architecture_deep_dive.md).

**Main libraries:** Bloc (Cubit), go_router, get_it with injectable, Dio,
Drift, Freezed, Melos.

## Quick start

You need [fvm](https://fvm.app), or Flutter at the version in `.fvmrc`, and
the Android or iOS toolchain. Press **Use this template** on GitHub, or clone:

```bash
git clone https://github.com/brewkits/flutter-enterprise-template.git
cd flutter-enterprise-template
bash tools/setup.sh      # pinned Flutter, local .env, dependencies, generated code
bash tools/run_demo.sh   # the demo app with a mock server on your machine
```

Sign in as `alice@example.com` / `password123`. No backend or cloud account is
needed.

### Example apps

| App | Shows |
|---|---|
| [`demo_app`](examples/demo_app/README.md) | An offline till with a live kitchen board, and a panel that breaks the server while you sell ([3-minute script](doc/quay/demo-script.md)) |
| [`shop_app`](examples/shop_app/README.md) | A shop that guests browse; they sign in at the checkout and keep their cart |
| [`news_app`](examples/news_app/README.md) | Sign-in with an emailed code, and articles behind a subscription |

Run another one with `bash tools/run_demo.sh shop_app`. None of them changes
anything in `packages/`.

## Build your app

**1. Create it.** Android and iOS folders come configured for the base.

```bash
dart run tools/create_app.dart --name my_app --org com.example
```

**2. Add a feature:** a package with its layers, route and tests.

```bash
dart run tools/create_feature.dart --name orders --app apps/my_app
```

**3. Compose it.**

```dart
void main() => runFlutterBase(
  extensions: AppExtensions(
    environment: MyEnvironment.new,
    theme: (theme, base) => base.copyWith(primaryColor: const Color(0xFFB45309)),
    guestLocation: AppPageRoute.home,
    homeRoutes: [GoRoute(path: AppPageRoute.home, builder: (_, _) => const MyHome())],
    registerDependencies: registerOrdersFeature,
    routes: ordersRoutes,
    integrations: [SentryIntegration()],
  ),
);
```

After changing models or dependency registrations, regenerate the code for the
whole workspace: `fvm exec dart run melos run gen`.

**Using a repository of your own?** Take the packages by release tag; this
prints the blocks for your `pubspec.yaml`:

```bash
dart run tools/consumer_deps.dart --ref flutter_base-v1.1.0 flutter_base_runtime
```

The [app guide](doc/guides/new_app_on_base.md) goes from here to a store
release.

## Quality gates

Every push to `main` runs these on GitHub Actions. Pull requests run all but
the iOS device tests and the check for real certificate pins.

| Gate | Verifies |
|---|---|
| Static analysis | `very_good_analysis` and the base's own lint rules |
| Architecture | Package boundaries, dependency direction, unused dependencies |
| Public API | No unrecorded change to a package's public API |
| Tests | Unit, widget and golden tests, with a line coverage floor of 85 % |
| Device tests | The app against the mock server on an Android emulator and an iOS simulator |
| Supply chain | Known vulnerabilities, licences, secrets, actions pinned to a commit |
| Builds | Android and iOS |

Run them locally:

```bash
fvm exec dart run melos run analyze
fvm exec dart run melos run check:architecture
fvm exec dart run melos run test:all
```

## Security

- **Transport:** public-key pins on top of the normal certificate checks.
  Production builds refuse all traffic until you set your own pins.
- **Requests:** HMAC signatures with a key per session; the
  [backend contract](doc/architecture/hmac_session_keys.md) is documented.
- **Data:** tokens in Keychain or Keystore, an encrypted database, and known
  sensitive fields redacted from logs.
- **Sessions:** a session that ends clears its tokens and cached responses.
  Unsent writes stay with the account that made them.

The [self-review against OWASP MASVS](doc/audits/masvs_self_review.md) lists
what is covered, what your app must finish and what is open. It is not a
certification or a penetration test. Report vulnerabilities privately, as
described in [SECURITY.md](SECURITY.md).

## Compatibility

| | Supported |
|---|---|
| Flutter | 3.44.9, pinned in `.fvmrc` |
| Android | 8.0 (API 26) and later |
| iOS | 15.6 and later |
| Web, macOS, Windows | Not supported |
| Linux | The demo app only |

**Versioning.** Packages follow [Semantic Versioning](https://semver.org), and
each release is a set of git tags. Fixes ship as a new patch version for the
latest minor release. Changes are in the [changelog](CHANGELOG.md).

## Known limitations

- Google and Apple sign-in and store purchases are tested with fakes up to the
  plugin's border. Test them with your own accounts and products before
  release.
- Start-up time and smoothness have not been measured on physical phones.
- The backend is yours to build. The mock server implements the
  [API contract](tools/mock_server/openapi.yaml) for development and tests; do
  not deploy it.
- The Firebase files in the repository are placeholders. Replace them with
  your own before release.

## Documentation

| Topic | Start here |
|---|---|
| Build and release an app | [App guide](doc/guides/new_app_on_base.md) |
| Add a feature | [Feature guide](doc/architecture/modular_feature_creation_guide.md) |
| Set up CI and releases | [CI and release setup](doc/processes/ci_and_release_setup.md) |
| UI components | [Component catalog](doc/guidelines/component_catalog.md) |
| Everything else | [Documentation index](doc/INDEX.md) |

## Contributing

Bug reports and pull requests are welcome; start with
[CONTRIBUTING.md](CONTRIBUTING.md) and the [coding rules](RULES.md). If you
can do something only by editing `packages/`, an extension point is missing:
please open an issue.

## License

Copyright 2026 BrewKits. Licensed under the [Apache License 2.0](LICENSE).
