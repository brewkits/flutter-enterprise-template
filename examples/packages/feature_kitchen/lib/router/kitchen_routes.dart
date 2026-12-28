import 'package:feature_kitchen/presentation/kitchen_board_cubit.dart';
import 'package:feature_kitchen/presentation/kitchen_page.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:go_router/go_router.dart';

/// Path of the kitchen board.
const kitchenPath = '/kitchen';

final List<RouteBase> kitchenRoutes = [
  GoRoute(
    path: kitchenPath,
    builder: (context, state) => KitchenPage(cubit: di.get<KitchenBoardCubit>()),
  ),
];
