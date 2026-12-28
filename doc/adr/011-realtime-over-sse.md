# ADR-011: Realtime events over Server-Sent Events

**Status:** Accepted  
**Date:** 2026-12-20

## Context

The base had no server-to-client channel: screens that follow live data (an
order board, a status page) could only poll. A realtime channel must keep the
guarantees every other request has (auth and token refresh, HMAC signing, SSL
pinning) and must not lose or repeat events across dropped connections.

## Decision

Use Server-Sent Events, carried by the app's own Dio: `SseChannel` in
`core_network_api` implements `IRealtimeChannel`.

- The stream is an ordinary signed GET through the full interceptor chain;
  `no-cache` and `doNotRetry` keep the cache and retry interceptors off it.
- Reconnects send `Last-Event-ID`; events with a numeric id not greater than
  the last one delivered are dropped. A `reset` event means the server could
  not replay and the client must reload.
- No byte for `idleTimeout` (heartbeat comments included) counts as a dropped
  connection. Backoff doubles with full jitter; the server's `retry:` field
  replaces the minimum.
- HTTP 400, 403, 404 and 410 stop the channel (`failed`); anything else is
  retried.

WebSocket was not chosen: it needs its own auth, signing and pinning path,
and the use cases are one-way.

## Consequences and limits

- One-way only: clients still write through REST and the outbox.
- Each open channel holds one HTTP connection; share one channel per screen
  or feature.
- In the background the OS may close the connection; consumers reload on
  resume (or on `reset`) instead of trusting a long-lived stream.

## References

- [`SseChannel`](../../packages/core/core_network_api/lib/realtime/sse_channel.dart)
- Chaos scenario S7 in [`s6_s8_shop_test.dart`](../../packages/flutter_base_core/test/chaos/s6_s8_shop_test.dart)
