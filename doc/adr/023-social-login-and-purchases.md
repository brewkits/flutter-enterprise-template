# ADR-023: Social login and subscriptions are optional, and the backend decides

**Status:** Accepted
**Date:** 2026-12-27

## Context

Most consumer apps need sign-in with Google and Apple, and many sell a
subscription. Each brings native SDKs, setup at two companies, and a way to
lose a user's account or money when done carelessly. An app that needs
neither should not carry them (ADR-015).

## Decision

- **Two integration packages**, `flutter_base_social_login` and
  `flutter_base_purchases`. `check:lean` refuses their plugins in the
  runtime. The seams are in `feature_auth_api`: `SocialSignIn` and
  `ISocialLogin` for the login page, `IStoreSubscription` for the deletion
  dialog.
- **The app proves, the backend decides.** The app sends a signed token or a
  purchase; the session and the entitlement are the backend's answer. The
  contracts are in `doc/architecture/`, the mock server implements them.
- **`in_app_purchase`, not RevenueCat.** It is the Flutter team's, has no
  third party in the payment path, no fee and no extra data processor to put
  in the privacy forms. The price is that the backend must talk to two store
  APIs. A team without such a backend is better served by RevenueCat: write
  a `PurchaseStore`, or its own integration, around it.
- **A purchase is finished only after the backend granted it.**
- **Sign in with Apple on iOS only.** On Android it needs a web service and
  a redirect endpoint, for few users.

## Consequences

- The base cannot test a real sign-in or purchase: that needs an app's own
  ids and products. Everything up to the plugin's border is tested with
  fakes; the READMEs say what is left to try on a phone.
- `clearSession` deletes the stored entitlement; it is bound to the account
  as well.
- Trials, one-time products and changing plan inside the app are left out
  until an app needs them.
