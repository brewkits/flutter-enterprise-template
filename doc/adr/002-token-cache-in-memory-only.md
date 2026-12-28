# ADR-002: Keep the access-token cache in memory

**Status:** Accepted  
**Date:** 2026-04-13

## Context

`HeaderInterceptor` needs the current access token when preparing requests. Repeated storage reads add platform and plugin work, and concurrent cold-start requests should not trigger duplicate reads.

## Decision

`TokenCache` in `packages/core/core_global_states/lib/token_cache.dart` keeps the access token in memory after the first read. Concurrent callers share the same initial load. `LocalStorage` remains the persistent source of truth.

## Lifecycle

| Event | Behavior |
|---|---|
| First request in a process | Load from `LocalStorage` through `TokenCache.loadOnce()` |
| Successful token refresh | Persist the new token and update the cache |
| Logout or unrecoverable refresh failure | Invalidate the session and clear the cache. Storage is not read again until `set()` receives the next session's token (ADR-019) |
| `set()` or `invalidate()` while a load is running | The load's result is discarded |
| Process restart | Cache is empty; the next request loads from `LocalStorage` |

## Consequences and limits

- This is a performance and concurrency optimization, not a security boundary.
- An in-memory token may be observable on a compromised or instrumented device.
- Cache invalidation must remain synchronized with logout and refresh failure.
- The persistent storage implementation and its platform behavior are defined by `LocalStorage`; do not assume a particular encryption mechanism without checking that implementation.
