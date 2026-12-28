import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:feature_pos/router/quay_paths.dart';
import 'package:flutter_base_core/app/app_status_repository.dart';
import 'package:flutter_base_core/services/app_link_handler.dart';
import 'package:flutter_base_core/services/deep_link_policy.dart';
import 'package:flutter_base_demo_app/demo_extensions.dart';
import 'package:flutter_base_runtime/router/app_redirect.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// A link to a shift report (the "shift sent" notice, or
/// `flutterbasedemo://quay/shift/<id>`) opened while signed out survives the
/// login: the demo's own route, through the base's link handling.
void main() {
  const link = 'flutterbasedemo://quay/shift/s-42';
  const location = '$quayShiftPath/s-42';
  final reportRoute = demoExtensions.routes
      .whereType<GoRoute>()
      .singleWhere((r) => r.path == '$quayShiftPath/:shiftId')
      .path;

  setUp(pendingLocation.clear);

  test('the link maps to the report route, and the link policy lets it through', () {
    expect(toRouteLocation(Uri.parse(link)), location);
    expect(DeepLinkPolicy.standard.sanitize(location), location);
  });

  String? redirect({required bool sessionChecked, String? currentLocation}) => resolveAppRedirect(
    appStatus: AppStatus.normal,
    isAuthenticated: false,
    sessionChecked: sessionChecked,
    fullPath: reportRoute,
    location: location,
    currentLocation: currentLocation,
    pending: pendingLocation,
    openPaths: demoExtensions.openRoutes.toSet(),
  );

  test('cold start: the splash decides, and the report waits for it', () {
    expect(redirect(sessionChecked: false), AppPageRoute.root);
    expect(pendingLocation.value, location);
  });

  test('tapped on the login screen: login, then the report', () {
    expect(redirect(sessionChecked: true, currentLocation: AppPageRoute.login), AppPageRoute.login);
    expect(pendingLocation.take(), location, reason: 'MyApp opens it after the login, once');
  });

  test('the report a session was on when it ended is not kept for the next cashier', () {
    expect(redirect(sessionChecked: true, currentLocation: location), AppPageRoute.login);
    expect(pendingLocation.value, isNull);
  });
}
