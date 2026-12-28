import 'package:flutter_base_core/app/app_status_repository.dart';
import 'package:flutter_base_core/router/app_page_route.dart';

/// Holds the location a user tried to open before the app knew whether a
/// session exists (a cold-start deep link or notification tap).
///
/// The router parks the location here and shows the splash screen instead.
/// Once the splash check finishes and the user is authenticated (restored
/// session or a fresh login), the app takes the location exactly once and
/// navigates to it instead of the home screen.
class PendingLocation {
  String? _location;

  /// The parked location, if any. Read-only view for diagnostics and tests.
  String? get value => _location;

  /// Parks [location]. A later location replaces an earlier one, so the most
  /// recent link the user opened wins.
  void park(String location) => _location = location;

  /// Returns the parked location and clears it, so it is used only once.
  String? take() {
    final location = _location;
    _location = null;
    return location;
  }

  /// Drops the parked location without using it.
  void clear() => _location = null;
}

/// The app-wide pending location used by [buildAppRouter] and `MyApp`.
final pendingLocation = PendingLocation();

/// Pure redirect rules for the root `GoRouter`, kept outside the router so the
/// real logic can be unit tested without a widget tree.
///
/// * [fullPath] is the matched route pattern (`state.fullPath`).
/// * [location] is the concrete location the user asked for (`state.uri`).
/// * [sessionChecked] is false until the splash screen has decided whether a
///   stored session exists. Before that, a protected location is parked in
///   [pending] and the user is sent to the splash screen instead of login, so
///   a logged-in user who opens a deep link on a cold start is not bounced to
///   the login screen.
/// * [currentLocation] is the page shown when the redirect runs
///   (`routerDelegate.currentConfiguration`). Signed out after the check, a
///   protected location that differs from it is a new navigation (a deep link
///   or notification tap from the login screen) and is parked for after the
///   login. One equal to it is the page being left when the session ended,
///   and is not parked: the next person to sign in must not land on it.
/// * [openPaths] are route patterns that open whether or not the user is
///   signed in (`AppExtensions.openRoutes`): no login, and no bounce to home.
///   They too wait for the splash on a cold start: opened at once, they would
///   show a signed-in user as a guest and skip the check for a forced update.
/// * [guestLocation] is where a guest starts (`AppExtensions.guestLocation`).
///   A session that ends on a protected page leads there; asking for a
///   protected page still leads to login.
String? resolveAppRedirect({
  required AppStatus appStatus,
  required bool isAuthenticated,
  required bool sessionChecked,
  required String? fullPath,
  required String location,
  String? currentLocation,
  PendingLocation? pending,
  Set<String> openPaths = const {},
  String? guestLocation,
}) {
  // Force-update takes priority over every auth rule.
  if (appStatus == AppStatus.forceUpdate) {
    if (fullPath != AppPageRoute.forceUpdate) return AppPageRoute.forceUpdate;
    return null;
  }

  if (fullPath != null && openPaths.contains(fullPath)) {
    if (sessionChecked || isAuthenticated) return null;
    pending?.park(location);
    return AppPageRoute.root;
  }

  final isPublicPath = AppPageRoute.pathsToIgnoreCheckLogin.any(
    (p) => p == fullPath,
  );

  // Authenticated user on a public-only path (e.g. login) → home.
  if (isAuthenticated && isPublicPath && fullPath != AppPageRoute.root) {
    return AppPageRoute.home;
  }

  if (!isAuthenticated && !isPublicPath) {
    if (!sessionChecked) {
      // Cold start: we don't know yet whether a session exists. Remember where
      // the user wanted to go and let the splash screen decide.
      if (fullPath != null) pending?.park(location);
      return AppPageRoute.root;
    }
    if (location == currentLocation && guestLocation != null) return guestLocation;
    if (fullPath != null &&
        currentLocation != null &&
        currentLocation.isNotEmpty &&
        location != currentLocation) {
      pending?.park(location);
    }
    return AppPageRoute.login;
  }

  return null;
}
