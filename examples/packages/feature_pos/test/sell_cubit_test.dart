import 'package:bloc_test/bloc_test.dart';
import 'package:drift/native.dart';
import 'package:feature_pos/data/local/quay_database.dart';
import 'package:feature_pos/data/repository/quay_repository.dart';
import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/presentation/sell/sell_cubit.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:flutter_base_core/services/analytics_service.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  late QuayRepository repo;
  late LocalDatabase baseDb;
  late QuayDatabase quayDb;
  const tra = FakeShopRemote.menu;

  setUp(() {
    baseDb = LocalDatabase.forTesting(NativeDatabase.memory());
    quayDb = QuayDatabase.forTesting(NativeDatabase.memory());
    repo = QuayRepository(quayDb, FakeShopRemote(), baseDb.outboxDao, MockSyncTrigger());
  });
  tearDown(() async {
    await baseDb.close();
    await quayDb.close();
  });

  blocTest<SellCubit, SellState>(
    'adding twice counts two, removing goes back to one',
    build: () => SellCubit(repo),
    act: (c) => c
      ..add(tra[0])
      ..add(tra[0])
      ..add(tra[1])
      ..remove(tra[0]),
    verify: (c) {
      expect(c.state.qtyOf('tra_dao'), 1);
      expect(c.state.totalMinor, 35000 + 30000);
      expect(c.state.itemCount, 2);
    },
  );

  blocTest<SellCubit, SellState>(
    'the menu comes from the saved copy when the server cannot be reached',
    build: () {
      final offline = FakeShopRemote()..online = false;
      return SellCubit(QuayRepository(quayDb, offline, baseDb.outboxDao, MockSyncTrigger()));
    },
    act: (c) => c.refreshMenu(),
    verify: (c) => expect(c.state.menuFromCache, isTrue),
  );

  test('formatVnd groups thousands with dots', () {
    expect(formatVnd(0), '0đ');
    expect(formatVnd(35000), '35.000đ');
    expect(formatVnd(1234567), '1.234.567đ');
    expect(formatVnd(-5000), '-5.000đ');
  });

  test('each sale is an analytics event, with how it ended', () async {
    final recorded = RecordingAnalyticsService();
    final cubit = SellCubit(repo, analytics: AnalyticsService(recorded))..add(tra[0]);
    addTearDown(cubit.close);
    final shift = await repo.openShift('stall_a');

    await cubit.charge(shift);
    await pumpEventQueue();

    expect(recorded.events, ['quay_sale']);
    expect(recorded.parameters.single, {'status': 'paid', 'lines': 1});
  });
}
