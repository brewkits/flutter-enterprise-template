import 'package:feature_pos/presentation/orders/orders_cubit.dart';
import 'package:feature_pos/presentation/orders/orders_page.dart';
import 'package:feature_pos/presentation/quay_page.dart';
import 'package:feature_pos/presentation/quay_session_cubit.dart';
import 'package:feature_pos/presentation/sell/sell_cubit.dart';
import 'package:feature_pos/presentation/shift/shift_report_cubit.dart';
import 'package:feature_pos/presentation/shift/shift_report_page.dart';
import 'package:feature_pos/router/quay_paths.dart';
import 'package:feature_pos/presentation/widgets/menu_banner.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:feature_pos/l10n/quay_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_base_ui/components/biometric_gate.dart';
import 'package:go_router/go_router.dart';

export 'package:feature_pos/router/quay_paths.dart';

final List<RouteBase> quayRoutes = [
  GoRoute(
    path: quayPath,
    builder: (context, state) => QuayPage(
      session: di.get<QuaySessionCubit>(),
      sellCubit: di.get<SellCubit>(),
      bannerBuilder: (_) => const QuayMenuBanner(),
      onOpenOrders: (shift) => context.push('$quayOrdersPath/${shift.id}'),
      onShiftClosed: (shift) => context.push('$quayShiftPath/${shift.id}'),
    ),
  ),
  GoRoute(
    path: '$quayShiftPath/:shiftId',
    builder: (context, state) => ShiftReportPage(
      cubit: di.get<ShiftReportCubit>(),
      shiftId: state.pathParameters['shiftId']!,
      guard: lockedReport,
    ),
  ),
  GoRoute(
    path: '$quayOrdersPath/:shiftId',
    builder: (context, state) => OrdersPage(
      cubit: di.get<OrdersCubit>(),
      shiftId: state.pathParameters['shiftId']!,
    ),
  ),
];

/// The shift's takings are for the cashier: the report's figures open only
/// after a biometric check, and stay locked on a device without biometrics
/// (`openWhenUnavailable: false`); the app bar stays, to go back.
Widget lockedReport(Widget body, {IBiometricService? biometricService}) => Builder(
  builder: (context) {
    final s = QuayStrings.of(context);
    return BiometricGate(
      reason: s.reportUnlockReason,
      lockedMessage: s.reportLocked,
      openWhenUnavailable: false,
      biometricService: biometricService,
      child: body,
    );
  },
);
