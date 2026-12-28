import 'dart:async';

import 'package:feature_cockpit/data/mock_control_client.dart';
import 'package:feature_cockpit/data/outbox_feed.dart';
import 'package:feature_cockpit/domain/cockpit_models.dart';
import 'package:feature_cockpit/presentation/cockpit_cubit.dart';
import 'package:feature_cockpit/presentation/cockpit_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeControl implements MockControlClient {
  final applied = <Map<String, dynamic>>[];
  bool reachable = true;

  @override
  Future<void> apply(Map<String, dynamic> chaos) async {
    if (!reachable) throw StateError('down');
    applied.add(chaos);
  }

  @override
  Future<ServerSnapshot> snapshot() async {
    if (!reachable) throw StateError('down');
    return ServerSnapshot(
      chaos: applied.isEmpty ? const {} : {'fail_next': 3},
      stats: const {'requests': 42, 'idempotent_replays_total': 1},
      totals: const {'VND': 2000000},
      initialTotals: const {'VND': 2000000},
    );
  }
}

class _FakeFeed implements OutboxFeed {
  final ctrl = StreamController<List<OutboxRow>>.broadcast();

  @override
  Stream<List<OutboxRow>> watch() => ctrl.stream;
}

void main() {
  late _FakeFeed feed;
  late _FakeControl control;

  setUp(() {
    feed = _FakeFeed();
    control = _FakeControl();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 1300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const Scaffold(body: Center(child: Text('Trang của app'))),
        builder: (context, child) => CockpitOverlay(
          createCubit: () => CockpitCubit(control, feed, refreshEvery: const Duration(hours: 1)),
          child: child!,
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the app shows through; the edge tab opens the panel', (tester) async {
    await pumpApp(tester);
    expect(find.text('Trang của app'), findsOneWidget);
    expect(find.text('Buồng lái sự cố'), findsNothing);

    await tester.tap(find.byKey(const Key('cockpit.tab')));
    await tester.pumpAndSettle();
    expect(find.text('Buồng lái sự cố'), findsOneWidget);
    expect(find.text('Không có lỗi nào đang bật'), findsOneWidget);
    expect(find.text('Tổng tiền không đổi: không đồng nào sinh ra hay mất đi.'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a swipe to the left opens it too; the scrim closes it', (tester) async {
    await pumpApp(tester);
    await tester.fling(find.byKey(const Key('cockpit.tab')), const Offset(-200, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Buồng lái sự cố'), findsOneWidget);

    await tester.tap(find.byKey(const Key('cockpit.scrim')));
    await tester.pumpAndSettle();
    expect(find.text('Buồng lái sự cố'), findsNothing);
    await unmount(tester);
  });

  testWidgets('tapping a preset sends it to the mock server', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('cockpit.tab')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('cockpit.preset.server_errors')));
    await tester.pumpAndSettle();
    expect(control.applied.single, ChaosPreset.all.firstWhere((p) => p.id == 'server_errors').chaos);
    expect(find.text('Đã bật: Server lỗi 503 ba lần'), findsOneWidget);
    expect(find.text('fail_next: 3'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the outbox queue shows each row with its group and last error', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('cockpit.tab')));
    await tester.pumpAndSettle();
    expect(find.text('Trống: mọi lệnh đã gửi'), findsOneWidget);

    feed.ctrl.add(const [
      OutboxRow(id: 1, method: 'POST', path: '/v1/shop/orders', status: 'failed', retries: 2, group: 'order-1', lastError: 'connectionError'),
      OutboxRow(id: 2, method: 'POST', path: '/v1/shop/orders/1/pay', status: 'pending', retries: 0, group: 'order-1', account: 'user:1'),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('POST /v1/shop/orders'), findsOneWidget);
    expect(find.text('failed · thử 2 lần · order-1 · connectionError'), findsOneWidget);
    expect(find.text('pending · order-1 · user:1'), findsOneWidget, reason: 'whose write it is');
    expect(find.text('failed 1'), findsOneWidget);
    expect(find.text('pending 1'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the panel offers revoking every session and forcing an update', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('cockpit.tab')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Thu hồi mọi phiên đăng nhập'), 200);
    expect(find.text('Thu hồi mọi phiên đăng nhập'), findsOneWidget);
    expect(find.text('Ngừng hỗ trợ bản app này (bắt buộc cập nhật)'), findsOneWidget);
    await tester.tap(find.text('Ngừng hỗ trợ bản app này (bắt buộc cập nhật)'));
    await tester.pumpAndSettle();
    expect(control.applied.last, {'min_app_version': '999.0.0'});
    await unmount(tester);
  });

  testWidgets('without a mock server the panel says what it needs', (tester) async {
    control.reachable = false;
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('cockpit.tab')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cockpit.unreachable')), findsOneWidget);
    await unmount(tester);
  });
}
