# Bếp — live kitchen board (flutter_base demo)

Bếp ("kitchen") is the tablet behind the counter of [Quầy](../feature_pos/README.md).
Orders taken at any stall appear here as they are placed; the cook taps a
ticket to move it from **Mới** (new) to **Đang làm** (making) to **Xong, chờ
lấy** (ready), then hands it over.

It exists to show flutter_base's realtime channel on a bad network:

> Drop the Wi-Fi in the middle of a rush. When it comes back, every order is
> on the board, once, in the order it was placed.

## What it shows

| In the kitchen | Base capability | Proven by |
|---|---|---|
| New orders appear live | `SseChannel` over the app's Dio (auth, signing, pinning) | `kitchen_board_test.dart` |
| Wi-Fi drops mid-rush; nothing is lost or shown twice | `Last-Event-ID` resume, duplicate ids dropped (ADR-011) | S7 in `kitchen_board_test.dart` |
| Away so long the server forgot what was missed | `reset` event, then a full reload | `kitchen_board_test.dart` |
| An order placed while the board loads is not lost | The list answers with `last_event_id`; the stream opens from it; events that arrive during a load are held and applied after it | `kitchen_board_test.dart`, `kitchen_page_test.dart` |
| Taps while offline go out later, in order | Outbox dependency group `kitchen-<id>` (ADR-012) | `kitchen_board_test.dart` |
| Another tablet moved the order first | The refused move is undone, the board reloads, the cook is told | both test files |
| No battery spent in the background | The stream closes on pause and resumes from the last event | `kitchen_page_test.dart` |

On a tablet (600 dp or wider) the board is three columns; on a phone it is
three tabs.

## Two-device demo

1. Start the mock server and the demo app as in Quầy's README.
2. On both devices log in as `alice@example.com` / `password123` (one shop,
   two devices). Device A opens **Quầy**, device B opens **Bếp**.
3. Sell on A: the ticket appears on B. Tap **Bắt đầu làm** on B.
4. Turn off B's Wi-Fi (or run
   `curl -X POST localhost:8787/__chaos -d '{"drop_streams":true}'`), sell
   three orders on A, turn B's Wi-Fi back on: all three appear, once each.
   `GET /__stats` shows `stream_events_replayed`.
5. With B offline, move a ticket twice; it shows the cloud icon and
   "thao tác chờ gửi". Back online, the server gets both moves, in order.
