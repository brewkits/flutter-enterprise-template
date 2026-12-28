import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:feature_pos/data/local/quay_database.dart';
import 'package:feature_pos/data/repository/quay_repository.dart';
import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/presentation/orders/orders_cubit.dart';
import 'package:feature_pos/presentation/orders/orders_page.dart';
import 'package:feature_pos/presentation/quay_page.dart';
import 'package:feature_pos/presentation/quay_session_cubit.dart';
import 'package:feature_pos/presentation/sell/sell_cubit.dart';
import 'package:feature_pos/presentation/shift/shift_report_cubit.dart';
import 'package:feature_pos/presentation/shift/shift_report_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:feature_pos/router/quay_routes.dart' show lockedReport;
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/l10n/localizations_vi.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';
import 'support/quay_harness.dart' show FakeConnectivity;

void main() {
  late LocalDatabase baseDb;
  late QuayDatabase quayDb;
  late FakeShopRemote remote;
  late QuayRepository repo;
  late FakeConnectivity connectivity;
  late QuaySessionCubit session;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() {
    baseDb = LocalDatabase.forTesting(NativeDatabase.memory());
    quayDb = QuayDatabase.forTesting(NativeDatabase.memory());
    remote = FakeShopRemote();
    final trigger = MockSyncTrigger();
    when(trigger.call).thenAnswer((_) async {});
    repo = QuayRepository(quayDb, remote, baseDb.outboxDao, trigger);
    connectivity = FakeConnectivity();
    session = QuaySessionCubit(repo, connectivity, FakeBackgroundDelivery());
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.flutter.base/screen_protection'),
      (_) async => null,
    );
  });

  tearDown(() async {
    await session.close();
    await baseDb.close();
    await quayDb.close();
  });

  /// Lets real async work (drift) run, then draws a few frames. pumpAndSettle
  /// alone never lets drift's futures complete inside the fake clock.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 400)); // sheet animations
  }

  /// Unmounts the tree and lets drift close its stream queries for real, so
  /// no timer is left pending when the test ends.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await session.close();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump(const Duration(seconds: 1));
  }

  Shift? closedShift;

  Future<void> pumpQuay(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: QuayPage(
          session: session,
          sellCubit: SellCubit(repo),
          onOpenOrders: (_) {},
          onShiftClosed: (shift) => closedShift = shift,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('open a shift, sell two items, take payment: paid', (tester) async {
    await pumpQuay(tester);
    expect(find.text('Mở ca bán'), findsOneWidget);

    await tester.tap(find.byKey(const Key('quay.openShift')));
    await settle(tester);
    expect(find.text('Quầy A · Bán hàng'), findsOneWidget);
    expect(find.text('Trà đào'), findsOneWidget);

    await tester.tap(find.byKey(const Key('quay.item.tra_dao')));
    await tester.tap(find.byKey(const Key('quay.item.tra_dao')));
    await tester.tap(find.byKey(const Key('quay.item.banh_mi')));
    await tester.pump();
    expect(find.text('Thu 100.000đ'), findsOneWidget);

    await tester.tap(find.byKey(const Key('quay.charge')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('quay.confirmPay')));
    await settle(tester);

    expect(find.text('Đã thu'), findsOneWidget);
    expect(remote.paid, hasLength(1));
    await tester.tap(find.byKey(const Key('quay.newSale')));
    await settle(tester);
    expect(find.text('Chạm món để thêm vào đơn'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('offline: the sale is queued and the strip shows it', (tester) async {
    await tester.runAsync(() => repo.openShift('stall_a'));
    await pumpQuay(tester);
    connectivity.online = false;
    remote.online = false;
    await settle(tester);
    expect(find.text('Mất mạng, vẫn bán được'), findsOneWidget);

    await tester.tap(find.byKey(const Key('quay.item.tra_dao')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('quay.charge')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('quay.confirmPay')));
    await settle(tester);

    expect(find.text('Chờ gửi'), findsOneWidget);
    expect(remote.paid, isEmpty);
    await unmount(tester);
  });

  testWidgets('a sold-out item is refused and shown as not charged', (tester) async {
    final shift = (await tester.runAsync(() => repo.openShift('stall_a')))!;
    final order = (await tester.runAsync(() async {
      await repo.refreshMenu();
      final lyCuoi = (await repo.watchMenu().first).firstWhere((m) => m.id == 'ly_cuoi');
      return repo.sell(shift: shift, cart: [CartLine(item: lyCuoi, qty: 1)]);
    }))!;
    expect(order.status, OrderStatus.soldOut);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: OrdersPage(cubit: OrdersCubit(repo), shiftId: shift.id),
      ),
    );
    await settle(tester);

    expect(find.text('Hết hàng, không thu tiền'), findsOneWidget);
    expect(find.text('Đã thu 0đ'), findsOneWidget);
    expect(remote.paid, isEmpty);
    await unmount(tester);
  });

  testWidgets('closing the shift asks first, sends the close with its notice and opens the report', (tester) async {
    await tester.runAsync(() => repo.openShift('stall_a'));
    await pumpQuay(tester);

    await tester.tap(find.byKey(const Key('quay.closeShift')));
    await settle(tester);
    expect(find.text('Chốt ca?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('quay.confirmClose')));
    await settle(tester);

    expect(closedShift, isNotNull);
    final notice = remote.closes[closedShift!.id]!;
    expect(notice.title, 'Đã gửi xong ca Quầy A');
    expect(notice.deepLink, '/quay/shift/${closedShift!.id}');
    expect(find.text('Mở ca bán'), findsOneWidget, reason: 'back to opening a shift');
    await unmount(tester);
  });

  testWidgets('the shift report shows the count and the match with the server', (tester) async {
    final shift = (await tester.runAsync(() async {
      final s = await repo.openShift('stall_a');
      await repo.closeShift(s.id);
      return s;
    }))!;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ShiftReportPage(cubit: ShiftReportCubit(repo), shiftId: shift.id),
      ),
    );
    await settle(tester);

    expect(find.text('Báo cáo ca'), findsOneWidget);
    expect(find.byKey(const Key('quay.report.matches')), findsOneWidget);
    expect(find.text('0 đơn'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a link to a shift this account does not have says so', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ShiftReportPage(cubit: ShiftReportCubit(repo), shiftId: 'someone-elses-shift'),
      ),
    );
    await settle(tester);

    expect(find.byKey(const Key('quay.report.notFound')), findsOneWidget);
    expect(find.text('Chưa có đơn nào trong ca'), findsNothing);
    await unmount(tester);
  });

  group('the shift report is for the cashier', () {
    Future<void> pumpReport(WidgetTester tester, IBiometricService biometrics) async {
      final shift = (await tester.runAsync(() async {
        final s = await repo.openShift('stall_a');
        await repo.closeShift(s.id);
        return s;
      }))!;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: ShiftReportPage(
            cubit: ShiftReportCubit(repo),
            shiftId: shift.id,
            guard: (body) => lockedReport(body, biometricService: biometrics),
          ),
        ),
      );
      await settle(tester);
    }

    testWidgets('locked until a biometric check; the app bar stays', (tester) async {
      final biometrics = _Biometrics();
      when(biometrics.isAvailable).thenAnswer((_) async => true);
      when(() => biometrics.authenticate(localizedReason: any(named: 'localizedReason')))
          .thenAnswer((_) async => true);
      await pumpReport(tester, biometrics);

      expect(find.text('Báo cáo ca'), findsOneWidget, reason: 'title and back stay usable');
      expect(find.byKey(const Key('quay.report.matches')), findsNothing);
      expect(find.text('Doanh thu ca chỉ người thu ngân xem được.'), findsOneWidget);

      await tester.tap(find.text('Mở khoá'));
      await settle(tester);
      expect(find.byKey(const Key('quay.report.matches')), findsOneWidget);
      verify(() => biometrics.authenticate(localizedReason: 'Xác nhận là bạn để xem doanh thu ca')).called(1);
      await unmount(tester);
    });

    testWidgets('stays locked on a device without biometrics, and says why', (tester) async {
      final biometrics = _Biometrics();
      when(biometrics.isAvailable).thenAnswer((_) async => false);
      await pumpReport(tester, biometrics);

      await tester.tap(find.text('Mở khoá'));
      await settle(tester);
      expect(find.byKey(const Key('quay.report.matches')), findsNothing);
      expect(find.text(AppLocalizationsVi().biometricUnavailable), findsOneWidget);
      verifyNever(() => biometrics.authenticate(localizedReason: any(named: 'localizedReason')));
      await unmount(tester);
    });
  });
}

class _Biometrics extends Mock implements IBiometricService {}
