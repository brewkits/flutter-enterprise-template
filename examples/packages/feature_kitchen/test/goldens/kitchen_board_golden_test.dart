import 'package:alchemist/alchemist.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:feature_kitchen/domain/kitchen_models.dart';
import 'package:feature_kitchen/presentation/kitchen_board_cubit.dart';
import 'package:feature_kitchen/presentation/kitchen_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _Board extends MockCubit<KitchenBoardState> implements KitchenBoardCubit {}

KitchenOrder _o(String id, KitchenStatus status, {bool paid = true, KitchenStatus? sending, int minute = 0}) => KitchenOrder(
  id: 'order-$id',
  stallId: id.startsWith('b') ? 'stall_b' : 'stall_a',
  lines: const [KitchenLine(itemId: 'tra_dao', qty: 2), KitchenLine(itemId: 'banh_mi', qty: 1)],
  status: status,
  paid: paid,
  createdAt: DateTime(2026, 12, 20, 19, 30 + minute),
  sending: sending,
);

const _names = {'tra_dao': 'Trà đào', 'banh_mi': 'Bánh mì'};

Widget _app(KitchenBoardState state, Size size) {
  final cubit = _Board();
  when(() => cubit.state).thenReturn(state);
  return SizedBox.fromSize(
    size: size,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(fontFamily: 'Ahem'),
      home: BlocProvider<KitchenBoardCubit>.value(
        value: cubit,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Bếp'),
            actions: const [Padding(padding: EdgeInsets.only(right: 12), child: LiveBadge())],
          ),
          body: const KitchenBoard(),
        ),
      ),
    ),
  );
}

void main() {
  final rush = KitchenBoardState(
    loading: false,
    connection: RealtimeStatus.open,
    itemNames: _names,
    orders: [
      _o('a1', KitchenStatus.accepted),
      _o('b2', KitchenStatus.accepted, paid: false, minute: 1),
      _o('a3', KitchenStatus.accepted, sending: KitchenStatus.preparing, minute: 2),
      _o('a4', KitchenStatus.preparing, minute: 3),
      _o('b5', KitchenStatus.ready, minute: 4),
    ],
  );

  goldenTest(
    'kitchen board on a tablet: three columns, live',
    fileName: 'kitchen_board_tablet',
    // With no variant to run (see flutter_test_config.dart) goldenTest throws,
    // and depending on the moment that fails the file.
    skip: !AlchemistConfig.current().ciGoldensConfig.enabled,
    builder: () => _app(rush, const Size(1024, 640)),
  );

  goldenTest(
    'kitchen board on a phone: tabs, reconnecting, a move waiting to send',
    fileName: 'kitchen_board_phone',
    // With no variant to run (see flutter_test_config.dart) goldenTest throws,
    // and depending on the moment that fails the file.
    skip: !AlchemistConfig.current().ciGoldensConfig.enabled,
    builder: () => _app(
      KitchenBoardState(
        loading: false,
        connection: RealtimeStatus.reconnecting,
        itemNames: _names,
        orders: [_o('a1', KitchenStatus.accepted, sending: KitchenStatus.preparing), _o('a2', KitchenStatus.accepted, minute: 1)],
      ),
      const Size(390, 760),
    ),
  );
}
