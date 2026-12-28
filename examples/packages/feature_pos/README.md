# Quầy — offline point of sale (flutter_base demo)

Quầy ("counter" in Vietnamese) is a till for a pop-up stall at a concert or a
night market, where the network comes and goes. It exists to show what
flutter_base does when the network fails, not only when it works:

> Pull the plug, kill the app, skew the clock. Quầy still never charges anyone
> twice.

Money is fake: every account and payment token comes from
[`tools/mock_server`](../../../tools/mock_server/README.md).

## What it shows

| At the counter | Base capability | Proven by |
|---|---|---|
| Sell with no network; orders go out later, in order | Drift outbox, `OfflineWriteInterceptor`, `OutboxSyncWorker` | `quay_repository_test.dart` (offline, S11 app restart) |
| A payment is charged exactly once | Stable idempotency keys (`order-<id>`, `pay-<id>`), server idempotency | S8 in `quay_repository_test.dart` and core chaos tests |
| Another stall sold the last item: order refused, customer not charged | Outbox dependency groups (ADR-012): a refused order cancels its payment | S6 in `quay_repository_test.dart` |
| The till keeps its own tables | `openFeatureDatabase` (encrypted with the base key) | `open_encrypted_connection_test.dart` |
| Combo banner changed without a release | OTA module (SDUI + SHA-256 checksum) | mock server `/__modules`, `corrupt_module_next` |
| Payment code cannot be screenshotted | `ScreenProtector` on the payment sheet | manual |
| Each sale is an analytics event, sent only while the user allows analytics (asked on first start, changed in Settings → Privacy); the cockpit counts what the server received | `AppExtensions.extraConsentPurposes`, `ConsentGatedAnalyticsService`, `AnalyticsService.logFeatureEvent` | `examples/demo_app/test/consent_test.dart`, `sell_cubit_test.dart` |
| A shift's notice (or `flutterbasedemo://quay/shift/<id>`) opened while signed out opens that report after the login; another cashier is told it is not theirs | `AppLinkHandler` + `DeepLinkPolicy`, `PendingLocation`, account-scoped data | `examples/demo_app/test/deep_link_test.dart`, `sell_flow_test.dart` |
| The shift's takings open only after a fingerprint or face check, and stay locked on a device without biometrics | `BiometricGate(openWhenUnavailable: false)` around the report's figures; its texts and errors are translated codes | `the shift report is for the cashier` in `sell_flow_test.dart` |
| Close the shift with sales still queued; get told when they all went out, even with the app closed | `outbox_always` + delivery notice (ADR-013), background sync, deep link `/quay/shift/<id>` | `shift_close_test.dart` |
| The shift report's money matches the server's | `POST /v1/shop/shifts/{id}/close` answers the server's own count | `shift_close_test.dart` |
| A sale at another stall lowers the stock here at once | `SseChannel` (`stock.changed` events) | `live stock` tests in `quay_repository_test.dart` |
| Two cashiers share one till: Alice's queued sales never go out as Bob, and Bob never sees her shift. They go out as hers when she signs in again | Account-scoped outbox (ADR-019), base logout that runs every feature's session-end cleanup, Quầy's tables kept per account | S12 in `quay_repository_test.dart`, `quay_session_test.dart` |

Screens: open a shift (stall A or B) → sell (menu grid, network strip with the
number of writes waiting, cart) → take payment (fake wallet QR) → orders of
the shift, each with where it stands → close the shift → shift report (what
this device sold, and whether the server took exactly that money).

## Run it against the mock server

```bash
# 1. The fake backend (keep it running)
cd tools/mock_server && dart run bin/mock_server.dart --port 8787

# 2. Point the staging flavor at it. .env.mock is a tracked preset with no
#    real keys; it targets an Android emulator (10.0.2.2 is the host). For an
#    iOS simulator, a desktop or a phone, change apiUrl in it first.
#    (dev/demo flavors answer from static JSON and never reach the server.)
ENV_FILE=apps/flutter_base_app/environment/.env.mock bash tools/setup_env.sh
melos run gen

# 3. The demo app (no device-security integration, so an emulator is fine).
cd examples/demo_app && flutter run \
  --dart-define=OTA_MANIFEST_URL=http://10.0.2.2:8787/cdn/modules/manifest.json
```

Log in as `alice@example.com` / `password123`, then open **Quầy** on the
home screen.

## Things to try

- Turn on airplane mode, sell three orders, kill the app, open it again, turn
  airplane mode off: the three orders become **Paid**, once each.
- Sold out: on device A (stall A), offline, sell the **Ly sưu tầm** (1 in
  stock). On device B (stall B), online, sell it too. Bring A back online:
  A shows **Sold out, not charged**, and its payment was never sent.
- `curl -X POST localhost:8787/__chaos -d '{"drop_after_commit_next":1}'`
  before taking a payment: the response is lost after the server charged;
  the order still ends **Paid**, charged once (`GET /__state`).
- Switch cashiers with sales still queued: offline, sell two orders as
  `alice@example.com` and tap **Đổi thu ngân** (switch cashier). Turn
  airplane mode off (signing in needs the network) and sign in as
  `bob@example.com`. Bob sees no open shift and no writes waiting, and
  nothing of Alice's reaches the server; the cockpit shows her rows waiting.
  Switch back to Alice: her shift is back and both orders become **Paid**, as
  hers.
- Publish a new banner without a release:
  `curl -X POST localhost:8787/__modules -d '{"name":"quay_menu_banner","layout":{"type":"banner","props":{"text":"Hết bánh mì"}}}'`.

The kitchen board that goes with it is
[`feature_kitchen`](../feature_kitchen/README.md) (**Bếp** on the home screen).

- End of shift offline: turn on airplane mode, sell five orders, close the
  shift, kill the app, turn airplane mode off. The background task sends the
  orders, then the close, and a notification says the shift was sent. Tapping
  it opens the shift report, which says **Khớp** (matches). iOS decides when
  the background task runs; opening the app sends them at once.

In non-production builds, the orange tab on the right edge opens the
[resilience cockpit](../feature_cockpit/README.md), which breaks the mock
server for you.
