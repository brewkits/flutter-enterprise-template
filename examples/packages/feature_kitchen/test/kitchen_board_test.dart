import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:feature_kitchen/domain/kitchen_models.dart';
import 'package:feature_kitchen/presentation/kitchen_board_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kitchen_harness.dart';

List<String> ids(KitchenBoardState s, KitchenStatus c) => s.column(c).map((o) => o.id).toList();

/// The kitchen board on the real stack against the stateful mock server.
void main() {
  late KitchenHarness h;
  late KitchenBoardCubit board;

  setUp(() async {
    h = await KitchenHarness.start();
    board = h.board();
  });
  tearDown(() async {
    await board.close();
    await h.dispose();
  });

  Future<void> live() => until(board, (s) => s.connection == RealtimeStatus.open);

  test('loads open orders, then a new order arrives live, once', () async {
    await h.order('o1', {'tra_dao': 2});
    await board.start();
    expect(ids(board.state, KitchenStatus.accepted), ['o1']);
    expect(board.state.nameOf('tra_dao'), 'Trà đào');
    await live();

    await h.order('o2', {'banh_mi': 1});
    final s = await until(board, (s) => s.orders.length == 2);
    expect(ids(s, KitchenStatus.accepted), ['o1', 'o2']);
  });

  test('collected orders are not loaded', () async {
    await h.order('o1', {'tra_dao': 1});
    for (final st in ['preparing', 'ready', 'collected']) {
      await h.move('o1', st);
    }
    await h.order('o2', {'tra_dao': 1});
    await board.start();
    expect(board.state.orders.map((o) => o.id), ['o2']);
  });

  test('S7 at the kitchen: stream dropped while orders come in -> '
      'all of them appear after the reconnect, once, in order', () async {
    await board.start();
    await live();
    await h.order('o1', {'tra_dao': 1});
    await until(board, (s) => s.orders.length == 1);

    // Wi-Fi drops: the stream ends and reconnects keep failing.
    h.connectivity.online = false;
    await h.server.dropStreams();
    await until(board, (s) => s.connection == RealtimeStatus.reconnecting);
    for (var i = 2; i <= 5; i++) {
      await h.order('o$i', {'nuoc_mia': 1});
    }
    await h.move('o1', 'preparing');

    h.connectivity.online = true;
    final s = await until(board, (s) => s.orders.length == 5 && s.column(KitchenStatus.preparing).isNotEmpty);
    expect(ids(s, KitchenStatus.accepted), ['o2', 'o3', 'o4', 'o5']);
    expect(ids(s, KitchenStatus.preparing), ['o1']);
    expect(h.server.stats['stream_events_replayed'], greaterThan(0));
  });

  test('a resume point the server no longer holds reloads the board', () async {
    await board.start();
    await live();
    await h.order('o1', {'tra_dao': 1});
    await until(board, (s) => s.orders.length == 1);

    h.connectivity.online = false;
    await h.server.dropStreams();
    await until(board, (s) => s.connection == RealtimeStatus.reconnecting);
    await h.order('o2', {'tra_dao': 1});
    await h.order('o3', {'tra_dao': 1});
    // The events of o1..o3 fall out of the server's buffer.
    h.server.shop.events.removeRange(0, h.server.shop.events.length - 1);

    h.connectivity.online = true;
    final s = await until(board, (s) => s.orders.length == 3);
    expect(ids(s, KitchenStatus.accepted), ['o1', 'o2', 'o3']);
  });

  test('a tap moves the order along; the server follows', () async {
    await h.order('o1', {'tra_dao': 1});
    await board.start();
    await live();

    await board.advance('o1');
    expect(h.serverStatus('o1'), 'preparing');
    expect(ids(board.state, KitchenStatus.preparing), ['o1']);
    await board.advance('o1');
    expect(h.serverStatus('o1'), 'ready');
    await board.advance('o1');
    expect(h.serverStatus('o1'), 'collected');
    expect(board.state.orders, isEmpty);
  });

  test('offline taps wait in the outbox and reach the server in order', () async {
    await h.order('o1', {'tra_dao': 1});
    await board.start();
    await live();

    h.connectivity.online = false;
    await board.advance('o1');
    await board.advance('o1');
    expect(ids(board.state, KitchenStatus.ready), ['o1'], reason: 'the board moves at once');
    expect(board.state.waiting, 1);
    expect(h.serverStatus('o1'), 'accepted');

    h.connectivity.online = true;
    await h.worker.processOutbox();
    expect(h.serverStatus('o1'), 'ready', reason: 'preparing, then ready: same group, in order');
    final s = await until(board, (s) => s.waiting == 0);
    expect(ids(s, KitchenStatus.ready), ['o1']);
  });

  test('another device moved the order first: the tap is refused and the board shows the truth', () async {
    await h.order('o1', {'tra_dao': 1});
    await board.start();
    await live();
    // This tablet is in the background while another one moves o1 twice.
    await board.pause();
    await h.move('o1', 'preparing');
    await h.move('o1', 'ready');

    await board.advance('o1');
    expect(board.state.notice, KitchenNotice.moveRefused);
    final s = await until(board, (s) => s.column(KitchenStatus.ready).isNotEmpty);
    expect(ids(s, KitchenStatus.ready), ['o1']);
    expect(h.serverStatus('o1'), 'ready');
  });

  test('back from the background: what came in meanwhile shows', () async {
    await board.start();
    await live();
    await board.pause();
    await h.order('o1', {'tra_dao': 1});
    board.resume();
    final s = await until(board, (s) => s.orders.length == 1);
    expect(ids(s, KitchenStatus.accepted), ['o1']);
  });

  test('offline at start: the board loads once the stream is back', () async {
    await h.order('o1', {'tra_dao': 1});
    h.connectivity.online = false;
    await board.start();
    expect(board.state.loadFailed, isTrue);

    h.connectivity.online = true;
    final s = await until(board, (s) => !s.loadFailed && s.orders.length == 1);
    expect(ids(s, KitchenStatus.accepted), ['o1']);
  });
}
