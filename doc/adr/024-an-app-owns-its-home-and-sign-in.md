# ADR-024: An app owns its home and sign-in, and guests are allowed

**Status:** Accepted
**Date:** 2026-12-27

## Context

The base is a starting point for many kinds of commercial apps. Until now
every app on it opened on the base's sign-in page and then the base's home,
with email and password. A shop, a newspaper or an app with one-time codes
had to edit `packages/`, and with that lost easy updates of the base.

## Decision

- **The two paths stay, what is mounted there is the app's.**
  `AppPageRoute.home` and `AppPageRoute.login` are where the base goes after a
  sign-in and when one is needed. `homeRoutes` and `authRoutes` replace the
  pages. A list without its path stops the app at start with a clear error.
- **`guestLocation` opens the app without an account.** Pages in `openRoutes`
  are for all; every other page sends a guest to sign in and then on to where
  they were going. Without `guestLocation` nothing changes.
- **A 401 for a guest is only a refused request.** There is no session to end.
- **`ISessionStarter` is the one way in for a sign-in of the app's own.** The
  app calls its backend and hands over a `NewSession`; the integrity check,
  storage, signing key and device registration are the base's, the same for
  every way of signing in.
- **Storage keys are declared.** `StorageKey.app('cart')` must be in
  `AppExtensions.storageKeys`, or writing it throws. An undeclared key would
  outlive the session, and the next person on the device would find it. A key
  is cleared when the session ends unless it says `keptAfterSignOut`.
- **Error codes are open.** `ApiCode('shop.001')` is the app's, and
  `errorText` gives it words. It can also reword the base's codes.

## Consequences

- `examples/shop_app` and `examples/news_app` are two products built this way,
  with whole-app tests. If one of them needs `packages/` edited, an extension
  point is missing.
- An open page can see the session end while it is on screen. It must follow
  `AuthenticationCubit` for anything personal.
- `StorageKey` is a class and no longer an enum: a `switch` over it needs a
  default.
