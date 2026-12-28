# ADR-020: The order of the request chain, and what each interceptor owes the others

**Status:** Accepted
**Date:** 2026-12-26

## Context

`RestClient` builds one Dio chain. Dio runs request, response and error
interceptors in the order they were added. A request interceptor that ends a
request with `reject()` or `resolve()` skips the `onError`/`onResponse` of
every interceptor by default. The review of 1.0.0 found three bugs that came
from this:

1. `DedupInterceptor` tracks a GET from its `onRequest` to its
   `onResponse`/`onError`. When a later interceptor ended the request first
   (an open circuit, a signing failure, a mocked response), the leader never
   reported back. Every identical GET then waited 60 s and failed.
2. The proactive token refresh ran in `RefreshTokenInterceptor.onRequest`, at
   the end of the chain. The request had already been signed with the old
   session key, and only its Authorization header was swapped.
3. The circuit breaker counted its own refusals as failures.

## Decision

Order, as `RestClient._buildApiDio` adds them:

| # | Interceptor | Why here |
|---|---|---|
| 0 | SessionGuard | Stamps the request with the session it starts in, before anything can cache, queue or wait |
| 1 | OfflineCache | Before the connectivity check, which would reject an offline GET before the cache is consulted |
| 2 | Connectivity | Fails fast offline. Lets opted-in writes through to the outbox |
| 3 | OfflineWrite | Queues opted-in writes |
| 4 | Dedup | Shares one in-flight GET |
| 5 | Idempotency | Gives writes a key before they are signed |
| 6 | **proactiveRefresh** | Refreshes a token that is about to expire, **before** headers and signature are built |
| 7 | Header | Authorization and device headers from `TokenCache`. Refuses a request from an earlier session |
| 8 | Hmac | Signs what 6 and 7 produced |
| 9 | OutboxPurposeGuard | Refuses a purpose the user turned off, after every wait above and on each retry (ADR-025) |
| 10 | Retry | Retries transient failures |
| 11 | CircuitBreaker | Counts each request once, even across retries |
| 12 | RefreshToken | Answers a 401 with one shared refresh |

Rules:

- **Whatever uses the token, the cache or the outbox after a wait checks
  `SessionGuard.isStale` first** (ADR-019). The user may have changed.
- **An interceptor that ends a request in `onRequest` lets the others know.**
  It calls `handler.reject(err, true)` or `handler.resolve(response, true)`,
  as `CircuitBreakerInterceptor`, `HmacInterceptor` and `MockInterceptor` do.
  An interceptor that tracks requests (Dedup) can rely on seeing every end.
  A Dedup follower that waited `followerTimeout` sends its own request
  instead of failing.
- **RefreshToken hands a refused write to the outbox.** It is last, so what it
  refuses no other interceptor sees. The write that found out the session was
  over, or whose token could not be refreshed just then, was lost; now
  `OfflineWriteInterceptor.keep` queues it for the account that made it, and
  a later request of the same group with it.
- **An interceptor ignores the errors it raised itself.** For example, the
  circuit breaker does not count `CircuitOpenException`.
- **Opted-in offline requests skip the retry backoff, on purpose.** A network
  error on a request that opted into the offline cache or the outbox is
  answered from the cache or queued before `RetryInterceptor` sees it. The
  user gets the cached data or a "queued" result at once, instead of waiting
  up to about 14 s. The outbox retries queued writes itself.

## Consequences

- An app that adds its own interceptor after Dedup must follow the first
  rule, or identical GETs wait for `followerTimeout`.
- An app that builds its own Dio with `RefreshTokenInterceptor` must add
  `proactiveRefresh` ahead of its header and signing interceptors.
