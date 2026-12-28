# ADR-022: flutter_base_core is split into utils, storage and network

**Status:** Accepted
**Date:** 2026-12-27

## Context

`flutter_base_core` held the HTTP client, the encrypted database, logging,
localization, base cubits, services and server-driven UI: more than 140 files
in one package. Nothing stopped the logger from importing a cubit, and the
folders did import each other in both directions (`network` ↔ `app`,
`utils` ↔ `logger`, `utils` → `services`). A change to a date helper ran
every test of the client. Someone who needed only the database took all of it.

## Decision

- **Three packages come out, each importing only downwards.**

  | Package | Holds |
  | --- | --- |
  | `core_network` | `RestClient` and its interceptors, offline cache and outbox, session refresh, certificate pinning, background sync, signed OTA modules |
  | `core_storage` | the encrypted Drift database and its DAOs, secure storage, the first-launch marker |
  | `core_utils` | `Log` and redaction, signature checks, JWT, device data, pure helpers, `DeepLinkPolicy` |

  `IEnvironment`, `Flavor` and the global `environment`/`appSetting` are in
  `core_domain`: the client reads them and they are plain Dart. The class
  generated from `.env` (`Environment`) stays in `flutter_base_core`, so the
  build and release scripts do not change.
- **`flutter_base_core` keeps every old import path**, each a one-line
  export. Apps change nothing. There is one copy of each class and of the
  global state, whichever path it is imported by.
- **One module to register.** `FlutterBaseCorePackageModule` registers the
  three packages' modules first (utils, storage, network). An app must not
  list them as well: that would register everything twice.
- **Helpers that need more stay behind.** Whatever uses translations, the
  navigator, cubits or permission plugins is still in `flutter_base_core`.
- **Two guards.** `check:architecture` (rule 6) refuses an import upwards
  from `packages/core/`; pub accepts a cycle between path packages, so it
  would not notice. `check:api` follows exports into other packages, so a
  class lost in a move is reported as removed, and a move is not.

## Consequences

- A feature or tool can depend on `core_storage` or `core_utils` alone.
- injectable makes a class wait for an async singleton only when both are
  registered in the same package. `MinVersionChecker` needs `DeviceUtil`,
  which is now in another one, so it has a `create` factory that waits.
  Another class that takes an async singleton from a package below must do
  the same.
- New code imports the package that owns a class. The old paths are for apps
  that already use them; removing them would need a major version.
- Tests that need the whole client with the fake server (`test/chaos`,
  `test/crash`) stay in `flutter_base_core`, where everything meets.
