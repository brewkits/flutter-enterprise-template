# ADR-017: Ask before sending analytics and crash reports

## Status

Accepted (December 2026).

## Context

With the Firebase and Sentry integrations added, an app on the base sent
analytics events, performance traces and crash reports from its first launch,
before the user had been asked. GDPR (and similar laws in other markets)
expects consent before non-essential telemetry, and both app stores ask apps
to describe and limit what they collect. Every app built on the base would
otherwise have had to add its own consent step and wire it into each SDK.

## Decision

- Telemetry is grouped into two purposes, `analytics` and `crashReports`.
  Each integration declares the purposes it uses (`consentPurposes`).
- `ConsentMode.askFirst` is the default. The base shows one sheet after the
  first screen, with refusing as easy as agreeing, keeps the answer in
  `LocalStorage`, and offers the same switches in Settings.
- Until a purpose is allowed, the base itself holds it back: analytics calls
  are dropped by `ConsentGatedAnalyticsService`, crash reports and
  breadcrumbs by the runtime. Errors raised before the stored answer is read
  are held (at most 20) and sent only if crash reports turn out to be
  allowed.
- Each integration turns its SDK's own collection on or off in
  `applyConsent`, because SDKs collect outside the base (native crashes,
  automatic events). Firebase collection is off in the native config until
  then; Sentry is not started until allowed.
- `ConsentMode.notRequired` keeps the old behaviour for apps whose users
  agreed elsewhere.

## Consequences

- Errors and events from before the first answer are lost if the user never
  answers or says no. That is the point.
- Firebase starts collecting a few hundred milliseconds later on launches
  where it is allowed (after DI reads the answer); Sentry likewise starts
  after DI.
- An app that registers its own analytics service has to declare it with
  `extraConsentPurposes`, or the user is not asked about it.
