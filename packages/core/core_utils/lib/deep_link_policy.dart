import 'package:core_utils/log_util.dart';

/// Decides which in-app locations an external source may open.
///
/// Deep links (custom scheme, App Links / Universal Links) and push payloads
/// come from outside the app: any web page can fire `flutterbase://...`, and
/// anyone who can send a push chooses its `deep_link`. Without a check they
/// can drive the router to any route, including the debug menu in non-production
/// builds or `/federated/<name>`, which renders remote UI.
///
/// [standard] accepts a plain absolute path (`/orders/123?tab=2`) and refuses
/// anything else: other schemes or hosts, `//host`, backslashes, `..`
/// segments, control characters, very long input, and [blockedPrefixes].
/// Set [allowedPrefixes] to accept only the routes the app means to expose.
class DeepLinkPolicy {
  const DeepLinkPolicy({
    this.allowedPrefixes,
    this.blockedPrefixes = defaultBlockedPrefixes,
    this.maxLength = 2048,
  });

  /// Routes no external link may open.
  static const List<String> defaultBlockedPrefixes = <String>[
    '/debug-override',
    '/federated',
  ];

  /// The policy used by AppLinkHandler and PushNotificationService.
  static const DeepLinkPolicy standard = DeepLinkPolicy();

  /// When non-null, only locations under one of these prefixes are allowed.
  final List<String>? allowedPrefixes;
  final List<String> blockedPrefixes;
  final int maxLength;

  /// Whether [location] (path + optional query) may be opened.
  bool allows(String location) {
    if (location.isEmpty || location.length > maxLength) return false;
    if (!location.startsWith('/') || location.startsWith('//')) return false;
    if (location.contains(r'\') || location.contains('://')) return false;
    if (location.codeUnits.any((c) => c < 0x20 || c == 0x7f)) return false;

    final Uri uri;
    try {
      uri = Uri.parse(location);
    } on FormatException {
      return false;
    }
    if (uri.hasScheme || uri.hasAuthority) return false;
    final path = uri.path;
    // Checked on the raw text: Uri.parse already folds '.' and '..' away.
    final rawPath = location.split('?').first.split('#').first;
    bool isDot(String s) => s == '..' || s == '.';
    if (rawPath.split('/').any(isDot) || uri.pathSegments.any(isDot)) {
      return false;
    }

    bool under(String prefix) =>
        path == prefix || path.startsWith(prefix.endsWith('/') ? prefix : '$prefix/');

    if (blockedPrefixes.any(under)) return false;
    final allowed = allowedPrefixes;
    if (allowed != null && !allowed.any(under)) return false;
    return true;
  }

  /// [location] when [allows] accepts it, otherwise null (and a log line).
  String? sanitize(String? location) {
    if (location == null || location.isEmpty) return null;
    if (allows(location)) return location;
    Log.w('DeepLinkPolicy: refused external link to "$location"');
    return null;
  }
}
