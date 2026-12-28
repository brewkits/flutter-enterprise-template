# Quầy: a 3-minute demo script

> Pull the plug, kill the app, skew the clock. Quầy still never charges anyone
> twice.

Two devices, one laptop. Money is fake: every account comes from
`tools/mock_server`.

## Set up (before the audience arrives)

1. Laptop: `cd tools/mock_server && dart run bin/mock_server.dart --port 8787`.
2. Both devices: the demo app, staging flavor, pointed at the laptop (see
   [Quầy's README](../../examples/packages/feature_pos/README.md#run-it-against-the-mock-server)).
   Log in on both as `alice@example.com` / `password123`.
3. Device A (phone): **Quầy**, open a shift at stall A. Device B (tablet):
   **Bếp**. Allow notifications on A.
4. On A, open the cockpit (orange tab, right edge) and tap **Tắt hết lỗi**.
5. The first time the app opens, it asks whether it may send analytics
   (the consent sheet). On A, allow them; on B, either.
6. Enroll a fingerprint or face on A: the shift report opens only after a
   biometric check, and stays locked on a device without one. Android
   emulator: enroll in Settings → Security, then `adb -e emu finger touch 1`
   when asked. iOS simulator: Features → Face ID → Enrolled, then Matching
   Face when asked.

## The script

| Time | Do | Say | They see |
|---|---|---|---|
| 0:00 | Sell two peach teas on A, take payment | "A drinks stall at a night market. Sell, scan, paid." | A: **Đã thu**. B: the ticket appears at once. |
| 0:20 | On B, tap **Bắt đầu làm** | "The kitchen is another device. Orders arrive over a live stream." | The ticket moves to **Đang làm**. |
| 0:35 | A: airplane mode on. Sell three orders | "4G drops in the rush. The till keeps selling." | Network strip: **Mất mạng, vẫn bán được**, **3 lệnh chờ gửi**. |
| 0:55 | Kill the app on A. Open it again | "Even if the app dies, nothing is lost." | The three orders are still **Chờ gửi**. |
| 1:10 | A: airplane mode off | "Back online: they go out in order, each exactly once." | A: three **Đã thu**. B: three tickets, in order. |
| 1:30 | Cockpit → **Mất phản hồi sau khi server đã ghi**. Sell one | "Now the worst case: the server took the money and the answer got lost." | A: **Chờ gửi**; tap **Gửi ngay** on the network strip (or wait up to a minute), then **Đã thu**. Cockpit: **Lần trả lại theo idempotency** +1, **Bảo toàn tiền** green. Charged once. |
| 2:00 | Cockpit → **Cắt luồng đơn của bếp**. Sell one | "The kitchen's connection drops." | B: **Mất kết nối, đang nối lại**, then the ticket, once. |
| 2:20 | Sold out: on A offline, sell the **Ly sưu tầm** (1 left). On B's Quầy (or the laptop), sell it online. A back online | "Two stalls sold the last cup. The server decides." | A: **Hết hàng, không thu tiền**. The payment was never sent. |
| 2:40 | A: close the shift | "End of the night." | Shift report: totals, **Khớp** with the server. |
| 3:00 | — | "Every failure you just saw is a test in the repo." | — |

## Encore (40 seconds): two cashiers, one till

| Do | Say | They see |
|---|---|---|
| A: airplane mode on. Sell two orders. Tap **Đổi thu ngân**, confirm | "Shift change. Alice still has two sales waiting." | The login screen. |
| Airplane mode off. Sign in as `bob@example.com`, open **Quầy** | "Bob takes the till, online." | No open shift, no writes waiting. Cockpit: Alice's four rows still waiting, tagged with her account; none sent. |
| **Đổi thu ngân** again, sign in as Alice | "Alice comes back." | Her shift, open. Both orders **Đã thu**, delivered as hers. |

Sign in needs the network: log out offline, but turn airplane mode off
before signing in. B's kitchen is signed in as Alice, so it shows her
tickets, not Bob's: on the mock server each account has its own orders and
order stream (the stock is shared).

## Encore (20 seconds): consent that you can check

| Do | Say | They see |
|---|---|---|
| A: sell one. Cockpit → **Server** | "Each sale is an analytics event." | **Sự kiện analytics server đã nhận** +1. |
| A: Settings → Privacy → analytics off. Sell one | "She says no." | The counter does not move: nothing left the device. |
| Analytics on again, sell one | "And yes again." | +1. |

## Encore (30 seconds): the link waits for the login

The notice only comes while someone is signed in (nothing is sent for a
signed-out account), so get it first, then sign out.

| Do | Say | They see |
|---|---|---|
| A offline: sell one, close the shift. A online | "The shift goes out on its own." | The **shift sent** notification. Do not tap it yet. |
| Tap **Đổi thu ngân** | "Alice is handing over." | The login screen, the notice still in the tray. |
| Tap the notice | "She taps it on the login screen." | Still the login screen. |
| Sign in as Alice | "The app remembers where she was going." | Straight to that shift's report (behind the biometric check), not home. |

From outside the app, the same: `adb shell am start -a android.intent.action.VIEW -d "flutterbasedemo://quay/shift/<id>"` or `xcrun simctl openurl booted "flutterbasedemo://quay/shift/<id>"`, where `<id>` is the last of `curl -s localhost:8787/__shop | jq -r '.data.closed_shifts[-1]'`. Signed in as Bob instead, the link says the shift is not on his account.

## Encore: the backend ends what the app may do

| Do | Say | They see |
|---|---|---|
| A offline, sell one. On the laptop: `curl -X POST localhost:8787/__chaos -d '{"revoke_sessions":true}'` (A's cockpit cannot reach the server while A is offline). A online | "Security revokes every session." | The login screen. Cockpit: the sale still waiting, with Alice's account. Sign in as Alice: it goes out at once, once. |
| Cockpit → **Ngừng hỗ trợ bản app này**. Sell one | "The backend drops this release." | The update screen. Cockpit: the sale kept, retries 0. **Tắt hết lỗi**, restart the app: it goes out, once. |

## If something goes wrong on stage

- The kitchen shows nothing: check that both devices are logged in as the
  same user (one shop, two devices).
- A sale stays **Chờ gửi** online: tap **Gửi ngay** on the network strip, or
  open the cockpit and look at the outbox queue for the last error.
- The shift report says "Biometrics are not set up on this device" (or the
  Vietnamese text): A has no enrolled fingerprint or face. Enroll one (Set
  up, step 6) and tap **Mở khoá** again. This is on purpose: the takings
  never open without the check.
- The cockpit says it cannot reach the mock server: the app is not pointed at
  the laptop (`apiUrl`), or the server stopped.

## Recording the short video

Record the phone and tablet side by side with the cockpit visible, following
the table above. Keep the network strip and the kitchen's live badge in frame:
they carry the story without narration.
