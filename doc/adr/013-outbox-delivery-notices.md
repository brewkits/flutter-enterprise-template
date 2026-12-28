# ADR-013: Outbox delivery notices and writes that follow the outbox

**Status:** Accepted  
**Date:** 2026-12-22

## Context

A write queued offline may be delivered long after the screen that made it is
gone, by the background task with the app closed. The user then never learns
that their end-of-day work went out. Two related gaps showed up while building
Quầy's end-of-shift close:

1. A write that summarises earlier ones (closing a shift after its orders)
   must reach the server after them. Online, nothing made it wait: the outbox
   only queued it when offline or behind its own dependency group (ADR-012).
2. A row that failed while offline waited out its full backoff (up to ten
   minutes) after the network came back, because the backoff was set by the
   failure and nothing cleared it.

## Decision

- **Delivery notice.** A request may carry an `OutboxNotice` (title, body,
  in-app deep link) in the extra `outbox_notice`
  (`OfflineWriteInterceptor.noticeExtra`). It is stored with a queued row
  (`outbox_items.notice`, schema v7). When a worker completes that row's
  claim, it hands the notice to `IOutboxNoticeSink`; the default,
  `LocalNotificationNoticeSink`, shows a local notification, also from the
  background task's headless isolate. Only the worker that completed the
  claim shows it, so a notice is shown once. Rejected, cancelled and
  dead-letter rows show none; the app's own screens tell those.
- **Taps.** The notification's payload is the deep link, checked by
  `DeepLinkPolicy` like any external link. `PushNotificationService` now also
  reads `getNotificationAppLaunchDetails()`, so a tap that launches the app
  from a killed state is routed too (before, only taps while running were).
  The sink does not initialize the plugin again in the app's isolate, which
  would replace the tap handler.
- **Follow the outbox.** The extra `outbox_always` (`alwaysQueueExtra`) queues
  a write even online. Because the outbox sends strictly in order, it is
  delivered after every row queued before it. The caller starts a delivery
  cycle.
- **Reconnect.** When connectivity returns, `OutboxDao.retryFailedNow()` makes
  `failed` rows due at once, then a cycle runs. Retry counts are kept, so the
  dead-letter budget still holds.

## Consequences

- A notice needs notification permission; without it the write is still
  delivered and nothing fails.
- iOS decides whether and when the background task runs. The notice fires
  whenever delivery happens, including on the next app start.
- Put a notice on the last write of a unit of work: one notification per unit,
  shown only once everything before it went out.
