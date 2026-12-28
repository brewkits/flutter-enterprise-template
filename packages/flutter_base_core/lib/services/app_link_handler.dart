import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter_base_core/services/deep_link_policy.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';

/// Bridges OS-level deep links (iOS Universal Links / Android App Links,
/// plus custom URI schemes) into the app's internal router location string.
///
/// This is the Dart-side half only. The native app-side wiring already
/// exists — `AndroidManifest.xml` has an `autoVerify="true"` intent-filter
/// and `Runner.entitlements` has the `associated-domains` entitlement, both
/// for a placeholder domain (`app.example.com`). What's still missing is
/// the two **server-hosted** verification files that domain must serve for
/// the OS to actually trust the app-side config:
///   - iOS: `apple-app-site-association` at the domain's root.
///   - Android: `assetlinks.json` at `https://<domain>/.well-known/assetlinks.json`.
/// Until those are hosted, the OS will not route links for that domain to
/// this app, regardless of how correct the Dart/native app-side code is.
///
/// Wire [onLink] to your router (e.g. `GoRouter.go`) the same way
/// `IPushNotificationService.onNotificationTap` is wired in
/// `app_bootstrap.dart`'s `_initPushNotifications`.
@lazySingleton
class AppLinkHandler {
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;
  final _controller = StreamController<Uri>.broadcast();

  /// The link that cold-started the app, captured by [init].
  Uri? _initialUri;

  /// Set by [dispose]. [init] checks this after each `await` and no-ops the
  /// rest of its body if it's already true — without this, a Phoenix
  /// rebirth's `di.reset()` disposing this singleton (closing [_controller])
  /// WHILE [init] is still suspended on `getInitialLink()` would, on resume,
  /// assign a new [_sub] that calls `.add` on an already-closed controller
  /// (an uncaught `StateError` on the next link) and leave that subscription
  /// orphaned (nothing left alive to cancel it).
  bool _disposed = false;

  /// Emits the app's internal route location (path + query, scheme/host
  /// stripped) for every incoming deep link — both the link that cold-started
  /// the app (if any) and every link received while already running.
  ///
  /// See [deepLinkRouteStream] for why the cold-start link is delivered here
  /// on subscription rather than pushed into [_controller] directly inside
  /// [init].
  Stream<String> get onLink =>
      deepLinkRouteStream(initialUri: _initialUri, liveLinks: _controller.stream);

  Future<void> init() async {
    try {
      final initialUri = await _appLinks.getInitialLink();
      if (_disposed) return;
      _initialUri = initialUri;
    } on Object catch (e) {
      Log.e('AppLinkHandler: failed to read initial link', error: e);
    }

    if (_disposed) return;
    _sub = _appLinks.uriLinkStream.listen(
      _controller.add,
      onError: (Object e) => Log.e('AppLinkHandler: link stream error', error: e),
    );
  }

  @disposeMethod
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    _controller.close();
  }
}

/// Converts an external `https://example.com/orders/123?ref=push` (or a
/// custom-scheme `myapp://orders/123`) into the internal `/orders/123?ref=push`
/// location GoRouter expects. Top-level so it's testable without touching the
/// `app_links` platform channel.
///
/// Custom-scheme URIs need special handling: per standard URI grammar,
/// `myapp://orders/123` parses with `host="orders"` and `path="/123"` — the
/// first segment after `scheme://` is the authority/host, not the path,
/// unlike `https://` links where the host is the domain and irrelevant here.
String toRouteLocation(Uri uri) {
  final isWebScheme = uri.scheme == 'http' || uri.scheme == 'https';
  final path = !isWebScheme && uri.host.isNotEmpty
      ? '/${uri.host}${uri.path}'
      : uri.path;
  final normalizedPath = path.isEmpty ? '/' : path;
  return uri.hasQuery ? '$normalizedPath?${uri.query}' : normalizedPath;
}

/// Replays [initialUri] (mapped through [toRouteLocation]) to whoever
/// subscribes, then forwards every event from [liveLinks].
///
/// Exists to avoid a broadcast-stream footgun: [StreamController.broadcast]
/// drops any event added before a listener subscribes. The real caller
/// (`AppLinkHandler`) can only call `.listen()` on [AppLinkHandler.onLink]
/// *after* `await init()` returns, so pushing the cold-start link straight
/// into the controller during `init()` — before that `.listen()` call has
/// happened — would silently lose it. Because this is a generator function,
/// none of its body runs until something subscribes, so [initialUri] is
/// captured lazily at subscription time instead.
///
/// Top-level and pure (no `AppLinks` platform-channel dependency) so it's
/// testable with a plain fake [Stream] in place of the real link stream.
///
/// Locations [policy] refuses are dropped — see [DeepLinkPolicy].
Stream<String> deepLinkRouteStream({
  required Uri? initialUri,
  required Stream<Uri> liveLinks,
  DeepLinkPolicy policy = DeepLinkPolicy.standard,
}) async* {
  if (initialUri != null) {
    final location = policy.sanitize(toRouteLocation(initialUri));
    if (location != null) yield location;
  }
  yield* liveLinks
      .map((uri) => policy.sanitize(toRouteLocation(uri)))
      .where((location) => location != null)
      .cast<String>();
}
