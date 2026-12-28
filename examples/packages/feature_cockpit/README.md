# Buồng lái sự cố — resilience cockpit (flutter_base demo)

An orange tab on the right edge of every screen, in non-production builds of
`examples/demo_app`. Tap it (or swipe it left) and a panel opens over the app:

- **Break something**: one tap switches a fault on in `tools/mock_server`:
  a response lost after the server committed (S8), the kitchen's order stream
  cut (S7), three 503s, a 2-second delay, a server clock 10 minutes off
  (S10), a corrupted OTA banner (S9), every token expired, every session
  revoked (S14: the app signs out, the outbox keeps the writes for their
  account), this app version no longer supported (S13: the update screen
  shows, queued writes are kept for the updated app). **Switch all faults
  off** resets them; after the update screen, restart the app.

  There is no "wrong certificate" fault: the mock server speaks plain HTTP,
  so the cockpit could only pretend. Pinning is proven by
  `flutter_base_core`'s pinning tests, against a real TLS server with a
  certificate that does not match the pins.
- **Switched on**: the faults active right now, read from `GET /__chaos`.
- **Outbox queue**: every row of the device's own outbox, live, with its
  status, retries, dependency group, account and last error. Rows leave it as
  they are delivered. It shows every account's rows, including those of an
  account that is not signed in: the app itself never does (ADR-019). This
  is what lets you watch a signed-out cashier's sales wait.
- **Money conserved**: `GET /__state` compares every currency's total with the
  total at seeding. Money only moves between accounts, so they must stay
  equal whatever you break.
- **Server**: analytics events received (non-production builds send their
  analytics to the mock server, behind the user's consent), requests,
  idempotent replays, chaos failures, responses dropped
  after commit, events replayed on reconnect, open streams, transactions,
  token refreshes (`GET /__stats`).

The server is read every 2 seconds while the panel is open, never while it is
closed. The cockpit talks to the control plane (`/__*`) with a bare Dio on
the API's host: no auth, no signing, no retries, no outbox.

## Safety

- `examples/demo_app` registers it only when the flavor is not `production`
  (`cockpitEnabled`), and only through `AppExtensions.appBuilder`; the base
  app knows nothing of it.
- Against a real backend the control plane answers 404 and the panel says it
  needs the mock server. It never sends anything else.

## A 3-minute run

1. Open Quầy on one device and Bếp on another (see Quầy's README).
2. Cockpit → **Mất phản hồi sau khi server đã ghi**, then take a payment: the
   till shows the sale queued, then **Đã thu**; **Lần trả lại theo
   idempotency** goes up by one and **Bảo toàn tiền** stays green.
3. Cockpit → **Cắt luồng đơn của bếp**, sell twice: the kitchen shows
   **Mất kết nối, đang nối lại**, then both tickets, once each.
4. Cockpit → **Server lỗi 503 ba lần**, sell: the outbox queue shows the row
   failing and retrying, then empty.
