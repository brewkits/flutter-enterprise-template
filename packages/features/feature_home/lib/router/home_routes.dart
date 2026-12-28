import 'package:feature_home/presentation/home_cubit.dart';
import 'package:feature_home/presentation/home_page.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:core_domain/router/app_page_route.dart';
import 'package:go_router/go_router.dart';

/// Route definitions owned by the [home] feature.
final List<RouteBase> homeRoutes = [
  GoRoute(
    path: AppPageRoute.home,
    builder: (context, state) => HomePage(cubit: di.get<HomeCubit>()),
  ),
];
