/// Interface for top-level navigation within the modular application.
///
/// This provides a decoupled way for features and core layers to request
/// navigation without depending on the concrete GoRouter implementation
/// in the app shell.
abstract class INavigationService {
  /// Navigate to [location], replacing the entire back stack.
  void goTo(String location, {Object? extra});

  /// Push [location] onto the page stack.
  Future<T?>? push<T extends Object?>(String location, {Object? extra});

  /// Replace the top-most page with [location].
  void pushReplacement(String location, {Object? extra});

  /// Pop the top-most page.
  void pop<T extends Object?>([T? result]);

  /// Navigate to a **federated module route**.
  ///
  /// Resolution order:
  /// 1. If [localRouteOverrides] contains [moduleName], navigate to that path.
  /// 2. Otherwise push the SDUI-rendered OTA module at the federated route
  ///    (`/federated/<moduleName>`).
  ///
  /// Register local overrides at app startup:
  /// ```dart
  /// di.get<INavigationService>().registerFederatedRoute(
  ///   'promo_banner', '/promotions/summer-sale',
  /// );
  /// ```
  void navigateFederated(String moduleName);

  /// Registers a local GoRouter path that takes priority over the OTA renderer
  /// for [moduleName]. Call this from feature packages that provide a native
  /// implementation of the module.
  void registerFederatedRoute(String moduleName, String localPath);
}
