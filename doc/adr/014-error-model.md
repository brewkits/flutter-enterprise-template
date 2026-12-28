# ADR-014: One error model with stable codes

**Status:** Accepted  
**Date:** 2026-12-22

## Context

Running the demo app for real showed what the review (items N1, N2, N3, N13)
had found in the code:

- `BaseRepository` turned every `ApiException` into
  `ServerFailure('Server error')` and dropped its code. A session the
  interceptor gave up on became `UnexpectedFailure(e.toString())` and never
  reached sign-out.
- Only `Exception`s were caught; a `TypeError` from a bad JSON cast escaped
  the repository.
- `AppFailure.toErrorMessage` kept the text and lost the code, so the page had
  nothing to translate. The home screen showed Dio's own English error text
  because its data source called Dio directly.
- A 404 without a server code, a missing connection flagged by an
  interceptor, and a pinning failure all came out with no code. A server's
  202 Accepted was thrown as an error.
- Features that needed request options (`extra` for the outbox, headers)
  had to use the raw Dio, because `BaseRemoteDataSource` took none.

## Decision

1. **Every failure has a code.** `AppFailure` carries an `ApiCode`.
   `ApiCode.forHttpStatus` gives one when the server sends none
   (400, 401, 403, 404, 409, 422, 429, 5xx). New codes: `conflict`,
   `queuedOffline`, `requestCancelled`, `sslPinningFailed`, `emailRequired`,
   `passwordRequired`.
2. **One mapping.** `failureFrom(Object)` in `core_error` turns anything
   thrown into an `AppFailure`. `BaseRepository.executeApi`,
   `BaseCubit.requestResult` and the request mixin all use it, and all catch
   `Error`s as well as `Exception`s.
3. **Messages are for unknown codes only.** A known code is translated by the
   UI; `message` keeps the server's text only for a code the app does not
   know (a feature's own, like `shop.001`). An exception's `toString()` is
   never user text.
4. **Only a dead session ends the session.** `AuthFailure` comes from
   `UnauthorizedException` (the refresh interceptor gave up) or a server
   `auth.005`. A plain 401 that reaches a repository comes from a public
   endpoint, such as a wrong password at login, and stays a `ServerFailure`.
5. **One table of words.** `errorTextFor` (flutter_base_core
   `error/error_text.dart`) maps a code to the user's language; pages,
   toasts and widgets outside a page all use it. The lines are written for
   users, in en, vi and ja.
6. **Features never touch the raw Dio for API calls.** `BaseRemoteDataSource`
   takes `Options` and a `CancelToken` on every call. The analyzer plugin rule
   `no_direct_dio_in_feature` reports `getDio()` in `feature_*` packages; a
   real need (a stream, a third-party host without the envelope, the token
   refresher) is marked with `// ignore:` and the reason.

| Thrown | Failure | Code |
|---|---|---|
| `QueuedOfflineException` | `QueuedFailure` | `queuedOffline` |
| `UnauthorizedException`, server `auth.005` | `AuthFailure` | `sessionExpired` |
| network `ApiException`, `NoConnectivityException`, `TimeoutException` | `NetworkFailure` | `networkError` |
| `CircuitOpenException` | `ServerFailure` | `serviceUnavailable` |
| `SslPinningException` | `SecurityFailure` | `sslPinningFailed` |
| other `ApiException` | `ServerFailure` | the server's, else from the status |
| anything else | `UnexpectedFailure` | none (generic line) |

## Consequences

- A new kind of failure is one `ApiCode`, one line in `errorTextFor` and its
  `.arb` lines. A feature-specific code needs nothing: the server's message is
  shown.
- Breaking: failure equality includes the code; tests that mock Dio verbs
  called through `BaseRemoteDataSource` now see `options` and `cancelToken`;
  a server 202 is a success.
- The plugin rule only runs when the analyzer is started from the repository
  root (`dart analyze` at the root, or the IDE on the root folder), where the
  root `analysis_options.yaml` enables it.
