import 'dart:convert';

import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:feature_kitchen/presentation/kitchen_board_cubit.dart';
import 'package:feature_kitchen/presentation/kitchen_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_remote.dart';

void main() {
  late FakeKitchenRemote remote;

  setUp(() => remote = FakeKitchenRemote([ticket('o1', qty: 2), ticket('o2', item: 'banh_mi')]));

  Future<void> pumpBoard(WidgetTester tester, {Size size = const Size(1200, 800)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: KitchenPage(cubit: KitchenBoardCubit(remote)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Map<String, dynamic> json(String id, String status) => {
    'id': id,
    'stall_id': 'stall_b',
    'lines': [
      {'item_id': 'tra_dao', 'qty': 1},
    ],
    'status': status,
    'paid': true,
    'created_at': DateTime.utc(2026, 12, 20, 3, 30).toIso8601String(),
  };

  testWidgets('a tablet shows three columns, live', (tester) async {
    await pumpBoard(tester);
    expect(find.text('Mới (2)'), findsOneWidget);
    expect(find.text('Đang làm (0)'), findsOneWidget);
    expect(find.text('Xong, chờ lấy (0)'), findsOneWidget);
    expect(find.text('2 × Trà đào'), findsOneWidget);
    expect(find.text('Trực tiếp'), findsOneWidget);
  });

  testWidgets('a phone shows the columns as tabs', (tester) async {
    await pumpBoard(tester, size: const Size(400, 800));
    expect(find.byType(TabBar), findsOneWidget);
    expect(find.text('Mới (2)'), findsOneWidget);
  });

  testWidgets('a new order from the stream lands in Mới', (tester) async {
    await pumpBoard(tester);
    remote.channel.push(RealtimeEvent(id: '11', type: 'order.created', data: jsonEncode(json('o9', 'accepted'))));
    await tester.pumpAndSettle();
    expect(find.text('Mới (3)'), findsOneWidget);
    expect(find.text('Quầy B'), findsOneWidget);
  });

  testWidgets('an event already in the load is not applied twice', (tester) async {
    await pumpBoard(tester);
    remote.channel.push(RealtimeEvent(id: '9', type: 'order.created', data: jsonEncode(json('o9', 'accepted'))));
    await tester.pumpAndSettle();
    expect(find.text('Mới (2)'), findsOneWidget);
  });

  testWidgets('tapping Bắt đầu làm moves the ticket to Đang làm', (tester) async {
    await pumpBoard(tester);
    await tester.tap(find.text('Bắt đầu làm').first);
    await tester.pumpAndSettle();
    expect(find.text('Đang làm (1)'), findsOneWidget);
    expect(remote.moves, ['o1:preparing']);
  });

  testWidgets('offline, a move waits and the board says so', (tester) async {
    await pumpBoard(tester);
    remote.online = false;
    await tester.tap(find.text('Bắt đầu làm').first);
    await tester.pumpAndSettle();
    expect(find.text('Đang làm (1)'), findsOneWidget);
    expect(find.text('1 thao tác chờ gửi'), findsOneWidget);
    expect(find.byKey(const ValueKey('sending')), findsOneWidget);

    // The server's event confirms it: nothing waits any more.
    remote.channel.push(
      RealtimeEvent(
        id: '12',
        type: 'order.status',
        data: jsonEncode({...json('o1', 'preparing'), 'stall_id': 'stall_a'}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 thao tác chờ gửi'), findsNothing);
  });

  testWidgets('a refused move tells the cook and puts the ticket back', (tester) async {
    await pumpBoard(tester);
    remote.refuse.add('o1');
    await tester.tap(find.text('Bắt đầu làm').first);
    await tester.pumpAndSettle();
    expect(find.text('Đơn này vừa được máy khác chuyển. Bảng đã cập nhật.'), findsOneWidget);
    expect(find.text('Mới (2)'), findsOneWidget);
  });

  testWidgets('a dropped stream shows that it is reconnecting', (tester) async {
    await pumpBoard(tester);
    remote.channel.setStatus(RealtimeStatus.reconnecting);
    await tester.pumpAndSettle();
    expect(find.text('Mất kết nối, đang nối lại'), findsOneWidget);
  });

  testWidgets('going to the background drops the stream; coming back resumes it', (tester) async {
    await pumpBoard(tester);
    final cubit = tester.element(find.byType(KitchenBoard)).read<KitchenBoardCubit>();
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
    // No frames while paused: check the cubit, not the screen.
    await tester.pump();
    expect(cubit.state.connection, RealtimeStatus.idle);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Trực tiếp'), findsOneWidget);
    expect(remote.channel.connects, 2);
  });

  testWidgets('leaving the page closes the stream', (tester) async {
    await pumpBoard(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    expect(remote.channel.disposed, isTrue);
  });
}
