import 'package:feature_partner_demo/presentation/partner_demo_cubit.dart';
import 'package:feature_partner_demo/presentation/partner_demo_page.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:go_router/go_router.dart';

export 'package:feature_partner_demo/presentation/partner_demo_cubit.dart';
export 'package:feature_partner_demo/presentation/partner_demo_page.dart';

/// Path of the partner demo page.
const partnerDemoPath = '/demo/partner';

final List<RouteBase> partnerDemoRoutes = [
  GoRoute(
    path: partnerDemoPath,
    builder: (context, state) =>
        PartnerDemoPage(cubit: di.get<PartnerDemoCubit>()),
  ),
];
