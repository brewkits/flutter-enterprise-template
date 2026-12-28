# Flutter Base mock server

A **stateful fake backend** used to *prove* flutter_base's resilience claims.
The static `MockInterceptor` (JSON files) cannot show that a payment is charged
exactly once; this server can, because it keeps a ledger, an idempotency store,
rotating tokens and verifies request signatures — and lets tests break it on
purpose.

> Fake data only. No real money, no real card numbers (cards expose four fake
> digits). Never deploy this.

```bash
cd tools/mock_server
dart pub get
dart run bin/mock_server.dart --port 8787     # MOCK_API_KEY overrides X-Api-Key
dart test                                     # 110 tests
```

Seed users: `alice@example.com` / `bob@example.com`, password `password123`.
Seed accounts: `acc_alice_usd` (1,000.00), `acc_alice_jpy`, `acc_bob_usd`, `acc_bob_jpy`.

## What it verifies (same rules as the client)
- **Envelope** `{"data":…, "error":{code,message}|null}` and `Date` header (the client syncs its clock from it).
- **HMAC**: `hex(HMAC-SHA256(xApiKey + deviceId, path + timestamp + canonicalQuery + canonicalBody))` — sorted keys, whole doubles as ints, ±5 min tolerance. The key material is client-held, so this is tamper/replay protection, not client authentication.
- **HMAC v2 (session key)**: login and refresh return `signing_key_id`, `signing_key` (32 bytes, base64url) and `signing_key_expires_at` (epoch s). A request with `X-Signature-Version: 2` is signed with that key over `FB-HMAC-SHA256-V2 \n METHOD \n path \n timestamp \n X-Nonce \n canonicalQuery \n canonicalBody`; the key must belong to the bearer token's session and a nonce is accepted once. `ServerConfig(requireSessionSignature: true)` rejects v1 on authenticated routes (`sign.005`); `issueSigningKeys: false` turns keys off. Contract: `doc/architecture/hmac_session_keys.md`.
- **JWT** access tokens (HS256, `exp`) and **single-use refresh tokens**; reusing one revokes the whole family.
- **Idempotency**: same `(user, X-Idempotency-Key)` ⇒ handler runs once and the stored response is replayed (`Idempotent-Replayed: true`); same key + different body ⇒ 422; still in flight ⇒ 409 + `Retry-After`.
- **Ledger**: integer minor units, balances never negative, per-currency totals conserved.

## Chaos control plane (never faulted itself)
| Endpoint | Purpose |
|---|---|
| `POST /__chaos` | merge settings (below); `{"reset":true}` clears; `{"expire_tokens":true}` revokes issued access tokens |
| `GET /__chaos` | current settings |
| `GET /__state` | balances, transactions, per-currency totals and the totals at seeding (`initial_totals_by_currency`): equal while no money was created or lost |
| `GET /__stats` | counters (`transfer_attempts`, `idempotent_replays`, `refresh_calls`, `hmac_failures`, `signed_v1`, `signed_v2`, …) |
| `POST /__sell` | the store's side of a purchase: `{product_id, account_token}` gives the token an app would get from it |
| `POST /__reset` | restore seed data, tokens, idempotency store, chaos |

Settings: `latency_ms`, `fail_rate` (seeded, reproducible), `fail_status`, `fail_next`, `close_next` (drop the connection **before** processing), `drop_after_commit_next` (**commit, then drop the connection** — "did my payment go through?"), `processing_delay_ms`, `clock_skew_ms`, `reject_path_prefix` + `reject_status` (permanent rejection).

`openapi.yaml` documents the API; `test/contract_test.dart` fails if it and the route table disagree.

## The two sample apps

`examples/shop_app`: `GET /v1/store/products` (public), `POST /v1/store/orders`,
`POST /v1/auth/register`. `examples/news_app`: `GET /v1/news` and
`GET /v1/news/{id}` (public; premium articles need a subscriber's token, else
403 `news.001`), `POST /v1/auth/code/request` and `/v1/auth/code/login` (the
code is always `123456`).

## Pop-up shop ("Quầy") demo

Backend for the Quầy demo app (offline point of sale with a live kitchen
board). Money is fake, in VND: `acc_alice_vnd` is the stall (starts at 0),
`acc_bob_vnd` the customer (2,000,000). Bob's demo payment token is
`demo-pay-bob`.

| Endpoint | Purpose |
|---|---|
| `GET /v1/shop/catalog` | Menu with live `stock` and a `version` bumped on every change. `ly_cuoi` starts with 1 left (scenario S6). |
| `GET /v1/shop/orders` | The caller's orders, oldest first (`?open=true` leaves out collected ones), and `last_event_id`: open the stream from it to miss nothing and repeat nothing. |
| `POST /v1/shop/orders` | Idempotent. Stock is decided here; not enough stock is **422 `shop.001`** (permanent, so the outbox does not retry it; 409 would be retried). |
| `POST /v1/shop/orders/{id}/pay` | Idempotent. Moves the total from the payer's wallet to the stall. A paid order is refused (`shop.003`) even with a new key. |
| `POST /v1/shop/orders/{id}/status` | Kitchen: `accepted → preparing → ready → collected`; repeating the current status is a no-op. |
| `POST /v1/shop/shifts/{id}/close` | Idempotent. Counts from the server's records what the shift's orders became (accepted, paid, money taken, missing); closing again answers the same report. |
| `GET /v1/shop/shifts/{id}` | The report of a closed shift; 404 until it is closed. |
| `GET /v1/shop/orders/stream` | Server-Sent Events: `order.created`, `order.paid`, `order.status`, `stock.changed`. `Last-Event-ID` (or `?last_event_id=`) replays what was missed; too old an id gets a `reset` event. Heartbeat comment every 15 s. |
| `GET /partner/todos/{id}` | Fake third-party host (no auth, no envelope), used by the partner demo. |
| `GET /cdn/modules/manifest.json` | Fake CDN (unsigned, no envelope): OTA module list with `sha256:` checksums. |
| `GET /cdn/modules/{name}.json` | SDUI body of a module (`quay_menu_banner`). |
| `POST /__modules` | Publish a new module version: `{"name": "...", "layout": {...}}`. |
| `POST /__telemetry` | An analytics event from the app (`{name, parameters}`), counted as `analytics_events` in `/__stats`. Non-production builds of the demo send theirs here, only while the user allows analytics. |
| `GET /__telemetry` | The last 50 events received. |
| `GET /__shop` | Menu, orders, last event id, open streams, ids of closed shifts. |

Extra chaos settings: `{"drop_streams": true}` ends every open event stream
(clients must reconnect with `Last-Event-ID`); `corrupt_module_next: N`
changes one byte of the next N module bodies, so their checksum fails.
