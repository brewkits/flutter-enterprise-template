# ADR-025: Turning a purpose off empties its part of the outbox

**Status:** Accepted
**Date:** 2026-12-28

## Context

Some data is sent only as long as the user wants it to be: a habit tracker, a
location history. When the user switches it off, writes made earlier may still
wait in the outbox, and they would go out as soon as the network is back.
Letting them drain and dropping them on the server is no answer: the data has
left the device by then.

A dependency group (ADR-012) does not fit. It ties together requests that rely
on each other, so one refused check-in would cancel all later ones.

Deleting the waiting rows is not enough either:

- A row that is being sent is put back in the queue when its request fails.
- `RetryInterceptor` sends a failed request again under the same claim, up to
  three times over about 14 s.
- A direct request that fails after the switch would be queued then.
- The background isolate may be the one that sends.

## Decision

A request may name its purpose with the request extra `outbox_purpose`
(`OfflineWriteInterceptor.purposeExtra`), stored in `outbox_items.purpose`
(schema 10). `OutboxPurposes` turns a purpose off and on for the signed-in
account.

- **One transaction** records the purpose in `outbox_purposes_off` and deletes
  its rows in every state, those being sent included. A worker can only finish
  or give back a row that still exists, so a deleted one cannot return.
- **Nothing of it is queued any more.** `OutboxDao.insertItem` checks the
  purpose in the transaction that adds the row.
- **Every attempt is checked** by `OutboxPurposeGuard`, after the token refresh
  and the signing, and again on each retry. A request from the outbox needs its
  row to be there still. The setting alone would let a request through when the
  purpose was turned off and on again in between. If the check itself fails, the
  request is not sent.
- **The request being sent is cancelled.** The worker watches the row it sends.
- Later rows of the same dependency group that have another purpose become
  `cancelled`, as they do after a refusal.
- A refused request fails as cancelled (`ApiCode.requestCancelled`), with an
  `OutboxPurposeOffException` as its cause.

## Consequences and limits

- What has left the device cannot be taken back. A request cancelled while it
  was being sent may have reached the server. If the user expects data already
  sent to be removed, the backend needs a call for that.
- A removed row looks the same as a delivered one: both are gone from the
  outbox. An app that takes "no row left" to mean "synced" must update its own
  records when it calls `turnOff`, or it shows unsent entries as sent.
- Rows that name no purpose are not removed, and are still sent. That includes
  rows queued before the app started naming it.
- A request that another isolate is sending at that moment is not cancelled,
  because its database object does not notice the change. It is not retried.
- A direct request (not from the outbox) that is already out is not cancelled.
  It is neither queued nor retried.
- The setting survives a logout, but not account deletion or the loss of the
  database file. The app's own setting is the source of truth and is applied
  again after each sign-in. An app that does not record who signs in gets a new
  `session:<uuid>` account at each login (ADR-019), so it depends on this.
- While nobody is signed in, a purpose that any account on the device turned
  off is refused, and `OutboxPurposes` throws a `StateError`.
- Only requests to the API through the base's `RestClient` (uploads included)
  that name their purpose are covered, not downloads or
  requests to other hosts. An SDK with a queue of its own is not.

## References

- [`OutboxPurposes`](../../packages/core/core_network/lib/outbox_purposes.dart)
- [`OutboxPurposeGuard`](../../packages/core/core_network/lib/interceptor/outbox_purpose_guard.dart)
- [`outbox_purposes_test.dart`](../../packages/flutter_base_core/test/chaos/outbox_purposes_test.dart)
