import 'package:flutter_base_core/services/deep_link_policy.dart';

/// Where a server-driven screen may send the user.
///
/// SDUI JSON comes from the network (and from OTA modules), so its actions
/// are treated like an incoming deep link: an in-app route must pass
/// [DeepLinkPolicy], and an external link must be `https` to a host the app
/// allows. Both SDUI renderers (core `SduiWidgetFactory` and the
/// `flutter_base_ui` registry) use this one policy.
///
/// Apps set their own hosts at start-up:
/// ```dart
/// SduiLinkPolicy.allowedHosts = ['example.com', 'help.example.com'];
/// ```
class SduiLinkPolicy {
  SduiLinkPolicy._();

  /// Hosts an SDUI `url` action may open, each also allowing its
  /// subdomains. Empty means no external link is allowed.
  static List<String> allowedHosts = const [];

  /// The routes policy for `navigate` / `push` actions.
  static DeepLinkPolicy routes = DeepLinkPolicy.standard;

  static const int _maxLength = 2048;

  /// Whether an in-app route from SDUI may be opened.
  static bool allowsRoute(String path) => routes.allows(path);

  /// Whether an external URL from SDUI may be opened: `https` only, no
  /// credentials in it, and a host from [allowedHosts]. `file:`, `intent:`,
  /// `javascript:` and plain `http:` are refused.
  static bool allowsUrl(String url) {
    if (url.isEmpty || url.length > _maxLength) return false;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    if (uri.userInfo.isNotEmpty) return false;
    final host = uri.host.toLowerCase();
    if (host.isEmpty) return false;
    return allowedHosts.any((allowed) {
      final a = allowed.toLowerCase();
      return host == a || host.endsWith('.$a');
    });
  }
}
