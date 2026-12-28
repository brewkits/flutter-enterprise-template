# ADR-019: One way to end a session, and an outbox scoped to its account

**Status:** Accepted
**Date:** 2026-12-26

## Context

A review of 1.0.0 found several ways the previous account's data outlived
its session:

1. Logout cleared the in-memory token before storage, so it could not be
   sent if clearing storage failed. A request that arrived in between read
   the token back from storage into `TokenCache`. A token refresh that was
   running during logout stored and cached new tokens for the session that
   had just ended.
2. A session the server ended through a `SessionExpiredEffect` only lost its
   in-memory token. The stored tokens and user stayed, and the next app start
   signed the user back in.
3. Queued writes did not record whose they were. After one account's
   session ended, the outbox worker sent its writes with the next account's
   token. While nobody was signed in, every row got a 401 until it was
   given up as `dead_letter`.
4. Logout deleted writes that were not synced yet. It did not revoke the
   session on the server, so a copied refresh token kept working.

## Decision

- **A session ends in `TokenCache.invalidate()`, and nothing brings it
  back.** After it, `loadOnce` and `loadSigningKeyOnce` do not read storage
  until `set()` receives the next session's token. A load still running when
  `set()` or `invalidate()` is called is discarded. `sessionEpoch` changes
  with each session end. `RefreshTokenInterceptor` compares it before and
  after a refresh and drops tokens that outlive their session. It also does
  not refresh for a 401 that arrives after the session ended.
- **Every session end runs the same cleanup.** `SessionRepository.invalidate()`
  runs the callbacks registered with `onSessionEnd`. `RestClient.init`
  registers one that clears the stored session and the API cache. The
  callbacks run one after another. They stop if a new session has already
  started, so they never delete the next session's data.
- **Queued writes belong to an account.** `OutboxAccount` names the
  signed-in session's account: `user:<id>` recorded at login, or a random
  `session:<uuid>` for a session that never said who it is. It is kept in
  `StorageKey.outboxAccount`, so the background isolate sees the same value,
  and `clearSession()` deletes it. Each row records its account
  (`outbox_items.account_id`, schema 8).
  - The worker, the group check and `OutboxMonitor` only consider rows of
    the signed-in account, and none while nobody is signed in.
  - Rows from before schema 8 have no account and are taken by the next
    session.
- **Logout keeps unsynced writes and ends the session on the server.**
  - `logout()` gives rows that have no account to the account logging out
    (`OutboxDao.assignUnowned`), clears everything else
    (`LocalDatabase.clearSessionData()`), then calls
    `POST /v1/auth/logout`.
  - That call revokes the refresh token's family: its refresh tokens, access
    tokens and signing keys. It is best effort: logout on the device never
    waits for it or depends on it.
  - Deleting the account still wipes the database.
- **Amended before 1.0.0: logout and account deletion end the session
  app-wide.** They finish with `SessionRepository.invalidate()`. The router
  goes to the login screen, and every `onSessionEnd` cleanup runs, a
  feature's own included. Before this, only a session the server ended ran
  them, and nothing in the app called logout: Settings now has a
  **Logout** entry (`LogoutUseCase`). A feature that keeps its own data does
  what Quầy does: it keeps the data per `OutboxAccount.active()`, and resets
  what it holds in memory when a session ends.

- **Amended before 1.0.0: a request belongs to the session that
  started it.** `SessionGuard` stamps each request with
  `TokenCache.sessionEpoch`. Sending, retrying, replaying after a 401,
  caching the answer and queuing the write all check it, and end the request
  with `SessionChangedException` (a cancelled `DioException`) when the
  session has changed. The outbox stamps each row with its account and
  epoch; a row met by a session change goes back to `pending`.
- **Amended before 1.0.0: one refresh across isolates.** The app and
  the background sync have separate memory but share the refresh token.
  `TokenRefreshLease`, a row in SQLite with an expiry, lets one refresh while
  the other waits and then uses the stored tokens. A process that dies
  releases the lease by letting it expire.

## Consequences

- Code that starts a session by writing the token to storage must also call
  `TokenCache.set()`, as the built-in login paths do. Otherwise the token is
  not picked up after a logout in the same process.
- An account's writes wait on the device until that account signs in again.
  On a shared device they stay stored meanwhile, payloads included, inside
  the encrypted database. They are never shown to or sent for another
  account.
- A backend should implement `POST /v1/auth/logout` (see `openapi.yaml`).
  Without it, logout still works on the device, and the server session lasts
  until its tokens expire.
