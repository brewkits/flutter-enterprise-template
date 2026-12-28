# ADR-012: Outbox dependency groups

**Status:** Accepted  
**Date:** 2026-12-20

## Context

The outbox delivers queued writes oldest first and parks a write the server
permanently refuses as `rejected`, then moves on to the next row. That is right
for independent writes, and wrong for writes that only make sense together:
an order and its payment. If the order is refused (sold out), the payment
behind it must not be sent. If the order is still queued, a payment made
online a moment later must not overtake it.

## Decision

A request may name a dependency group with the request extra
`outbox_group` (`OfflineWriteInterceptor.groupExtra`), stored in
`outbox_items.group_key` (schema v6).

- When a row ends `rejected` or `dead_letter`, the later open rows of its group
  become `cancelled`, with a reason naming the group and the refusal. They are
  never sent.
- While a group has open rows, a new request of that group is queued behind
  them even when the device is online (`Queued Behind Group`, HTTP 202).
- `cancelled` rows are shown by `OutboxMonitor.getAttention()` with the
  rejected and dead-letter rows, so the user learns the action did not happen.

The server stays the authority: a permanent business refusal must be a 4xx
other than 401, 408, 409, 425 or 429 (those are retried). A stock conflict is
therefore HTTP 422, not 409.

## Consequences and limits

- Groups give order and all-or-nothing per unit of work, not across units:
  rows of other groups and ungrouped rows behind a refused row are still sent.
- Compensation (refunding a payment that was already accepted) is not
  automatic; with groups it is rarely needed, because the dependent write is
  cancelled before it is sent.
- Choose one group per unit of work, e.g. `order-<id>`; a group that is never
  emptied delays every later request of that group.

## References

- [`OutboxSyncWorker`](../../packages/core/core_network/lib/outbox_sync_worker.dart)
- [`OfflineWriteInterceptor`](../../packages/core/core_network/lib/interceptor/offline_write_interceptor.dart)
- Chaos scenario S6 in [`s6_s8_shop_test.dart`](../../packages/flutter_base_core/test/chaos/s6_s8_shop_test.dart)
