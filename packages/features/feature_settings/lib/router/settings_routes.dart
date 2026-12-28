import 'package:feature_settings/presentation/cubit/settings_cubit.dart';
import 'package:feature_settings/presentation/view/settings_page.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:core_domain/router/app_page_route.dart';
import 'package:go_router/go_router.dart';

export 'package:feature_settings/presentation/cubit/settings_cubit.dart';
export 'package:feature_settings/presentation/view/settings_page.dart';

final List<RouteBase> settingsRoutes = [
  GoRoute(
    path: AppPageRoute.settings,
    builder: (context, state) => SettingsPage(cubit: di.get<SettingsCubit>()),
  ),
];
