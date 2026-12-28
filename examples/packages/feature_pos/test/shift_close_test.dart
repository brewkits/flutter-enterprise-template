import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/presentation/shift/shift_report_cubit.dart';
import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/quay_harness.dart';

/// Closing a shift on the real stack against the mock server: the close goes
/// out after every order of the shift, the server's count matches the
/// device's, and the "shift sent" notice fires once, when it is delivered.
void main() {
  late QuayHarness h;
  late Shift shift;

  const notice = OutboxNotice(title: 'Đã gửi xong ca Quầy A', body: 'Chạm để xem', deepLink: '/quay/shift/x');

  setUp(() async {
    h = await QuayHarness.start();
    await h.repo.refreshMenu();
    shift = await h.repo.openShift('stall_a');
  });
  tearDown(() async => h.dispose());

  Future<List<CartLine>> cart(String id, int qty) async {
    final item = (await h.repo.watchMenu().first).firstWhere((m) => m.id == id);
    return [CartLine(item: item, qty: qty)];
  }

  Future<ShiftReportState> reportOnceDone(ShiftReportCubit c) =>
      c.stream.firstWhere((s) => s.check == ServerCheck.done).timeout(const Duration(seconds: 5));

  test('online: the server counts what the device counts', () async {
    await h.repo.sell(shift: shift, cart: await cart('tra_dao', 2));
    await h.repo.sell(shift: shift, cart: await cart('banh_mi', 1));

    await h.repo.closeShift(shift.id, notice: notice);

    final report = (await h.repo.serverReport(shift.id))!;
    final summary = (await h.repo.watchShiftSummary(shift.id).first)!;
    expect(summary.paid, 2);
    expect(summary.paidTotalMinor, 2 * 35000 + 30000);
    expect(report.paid, 2);
    expect(report.matches(summary), isTrue);
    expect(h.notices.shown, hasLength(1), reason: 'the close was queued behind the outbox, then delivered');
  });

  test('offline: the close waits behind the queued sales, then counts all of them', () async {
    h.connectivity.online = false;
    for (final qty in [1, 2, 3]) {
      await h.repo.sell(shift: shift, cart: await cart('nuoc_mia', qty));
    }
    await h.repo.closeShift(shift.id, notice: notice);
    expect(await h.repo.watchCloseInFlight(shift.id).first, isTrue);
    expect(h.notices.shown, isEmpty);

    // Back online, the background task (here: the worker) sends everything.
    h.connectivity.online = true;
    await h.worker.processOutbox();
    await h.repo.reconcile();

    expect(await h.repo.watchCloseInFlight(shift.id).first, isFalse);
    final report = (await h.repo.serverReport(shift.id))!;
    expect(report.accepted, 3, reason: 'the close reached the server after all three orders');
    expect(report.paid, 3);
    expect(report.paidTotalMinor, 6 * 20000);
    expect(report.matches((await h.repo.watchShiftSummary(shift.id).first)!), isTrue);
    expect(h.notices.shown.single.deepLink, '/quay/shift/x');
  });

  test('S6 then close: the sold-out sale is missing on the server and the money still matches', () async {
    h.connectivity.online = false;
    await h.repo.sell(shift: shift, cart: await cart('ly_cuoi', 1));
    // Meanwhile another stall sells the last one online.
    h.server.shop.placeOrder(
      ownerId: 1,
      body: {
        'order_id': 'elsewhere',
        'stall_id': 'stall_b',
        'lines': [
          {'item_id': 'ly_cuoi', 'qty': 1},
        ],
      },
      now: DateTime.now(),
    );
    await h.repo.sell(shift: shift, cart: await cart('tra_dao', 1));
    await h.repo.closeShift(shift.id);

    h.connectivity.online = true;
    await h.worker.processOutbox();
    await h.repo.reconcile();

    final summary = (await h.repo.watchShiftSummary(shift.id).first)!;
    final report = (await h.repo.serverReport(shift.id))!;
    expect(summary.soldOut, 1);
    expect(summary.paid, 1);
    expect(report.missingOrderIds, hasLength(1));
    expect(report.matches(summary), isTrue);
  });

  test('the report screen waits while the close is queued, then shows the match', () async {
    h.connectivity.online = false;
    await h.repo.sell(shift: shift, cart: await cart('tra_dao', 1));
    await h.repo.closeShift(shift.id);

    final cubit = ShiftReportCubit(h.repo);
    addTearDown(cubit.close);
    await cubit.watch(shift.id);
    final waiting = await cubit.stream
        .firstWhere((s) => s.check == ServerCheck.waiting && s.summary != null)
        .timeout(const Duration(seconds: 5));
    expect(waiting.summary!.queued, 1);

    h.connectivity.online = true;
    final done = reportOnceDone(cubit);
    await h.worker.processOutbox();
    await h.repo.reconcile();
    final s = await done;
    expect(s.matches, isTrue);
    expect(s.server!.paid, 1);
  });

  test('closing twice does not send a second close', () async {
    await h.repo.closeShift(shift.id);
    await h.repo.closeShift(shift.id);
    expect(h.server.stats['idempotent_replays'] ?? 0, 0);
    expect(h.server.shop.shiftReports.keys, [shift.id]);
  });
}
