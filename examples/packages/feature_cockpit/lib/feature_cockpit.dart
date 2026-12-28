/// Buồng lái sự cố: the resilience cockpit of the Quầy demo, for
/// non-production builds against tools/mock_server.
library;

import 'package:core_network_api/i_rest_client.dart';
import 'package:feature_cockpit/data/mock_server_analytics.dart';
import 'package:feature_cockpit/presentation/cockpit_cubit.dart';
import 'package:feature_cockpit/presentation/cockpit_overlay.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';

export 'di/cockpit_di.module.dart' show FeatureCockpitPackageModule;

/// For `AppExtensions.appBuilder`: the cockpit over every page.
Widget cockpitAppBuilder(BuildContext context, Widget? child) =>
    CockpitOverlay(createCubit: di.get<CockpitCubit>, child: child ?? const SizedBox.shrink());

/// For `AppExtensions.overrideDependencies`: analytics that go to the mock
/// server, where the cockpit counts them.
IAnalyticsService mockServerAnalytics(IRestClient client) => MockServerAnalytics(client);
