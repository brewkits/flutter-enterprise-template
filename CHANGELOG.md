# Changelog

All notable changes to flutter_base are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).
Versioning follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [1.1.0] - 2026-12-28

### Added
- `OutboxPurposes`: a user can turn off everything sent for one purpose, such
  as a habit tracker. Its queued writes are deleted, one being sent is
  cancelled, and none is sent, retried or queued any more (ADR-025).

### Fixed
- When a queued write is refused, rows of another account that use the same
  dependency group key are no longer cancelled with it.

### Changed
- The local database is at schema 10. Existing databases upgrade by themselves.

## [1.0.0] - 2026-12-27

The first public release.

### Accounts
- Sign-in with a password, biometrics, Google and Apple, or the app's own way
  (`ISessionStarter`); guests (`guestLocation`); account deletion.
- Token refresh without races, also between the app and its background
  isolate, and one clean end of a session (ADR-019).

### Offline
- An outbox in an encrypted database: writes go out in order, once, and only
  for the account that made them, also from the background.
- Dependency groups and delivery notices (ADR-012, ADR-013).

### Payments
- `flutter_base_purchases`: subscriptions through the App Store and Google
  Play, granted after the backend confirms the purchase.

### Security and privacy
- Certificate and public-key pinning, requests signed with a key per session,
  encrypted storage, screenshot protection, an allow-list for deep links.
- Consent before analytics and crash reports (ADR-017).

### Building an app
- An app is a package of its own: `runFlutterBase` with `AppExtensions` takes
  its pages, brand, sign-in, languages, storage keys and error texts.
- Optional packages: Firebase, Sentry, device security, local notifications,
  social login and purchases. An app that does not add one does not ship its
  plugins (ADR-015).
- Generators for apps and features, and `tools/setup.sh` for a fresh clone.
- English, Japanese and Vietnamese, right-to-left layouts, tablets, light and
  dark themes.

### Examples and tools
- `demo_app`, `shop_app`, `news_app` and `blank_app`, with a mock server that
  can be broken on purpose.
- Checks for architecture, public API, licences, unused dependencies,
  translations and coverage; golden, end-to-end and device tests.

### Not proven yet
- Sign-in with real Google and Apple accounts, purchases in the real stores,
  and speed on phones.
