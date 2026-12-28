import 'dart:async';

import 'package:app_links_platform_interface/app_links_platform_interface.dart';
import 'package:flutter_base_core/services/app_link_handler.dart';
import 'package:flutter_test/flutter_test.dart';

/// Controllable fake for the `app_links` platform channel — lets tests drive
/// the exact timing of `getInitialLink()`/`uriLinkStream` instead of hitting
/// a real platform channel (which isn't available in a plain `flutter_test`
/// VM run). `AppLinksPlatform.instance` is the package's own public,
/// federated-plugin test seam.
class _FakeAppLinksPlatform extends AppLinksPlatform {
  Completer<Uri?>? initialLinkCompleter;
  final _uriStreamController = StreamController<Uri>.broadcast();

  @override
  Future<Uri?> getInitialLink() => initialLinkCompleter?.future ?? Future.value();

  @override
  Stream<Uri> get uriLinkStream => _uriStreamController.stream;

  void emitLink(Uri uri) => _uriStreamController.add(uri);

  void close() => _uriStreamController.close();
}

void main() {
  group('toRouteLocation', () {
    test('strips scheme and host from a Universal Link', () {
      expect(
        toRouteLocation(Uri.parse('https://example.com/orders/123')),
        '/orders/123',
      );
    });

    test('strips scheme and host from a custom-scheme link', () {
      expect(
        toRouteLocation(Uri.parse('myapp://orders/123')),
        '/orders/123',
      );
    });

    test('preserves the query string', () {
      expect(
        toRouteLocation(Uri.parse('https://example.com/orders/123?ref=push')),
        '/orders/123?ref=push',
      );
    });

    test('maps a link with no path to root', () {
      expect(toRouteLocation(Uri.parse('https://example.com')), '/');
    });

    test(
      'treats the domain as irrelevant for https links even if it matches a route',
      () {
        expect(
          toRouteLocation(Uri.parse('https://orders.example.com/123')),
          '/123',
        );
      },
    );

    test('handles a triple-slash custom scheme (empty host)', () {
      expect(
        toRouteLocation(Uri.parse('myapp:///orders/123')),
        '/orders/123',
      );
    });

    test('preserves multiple query parameters', () {
      expect(
        toRouteLocation(
          Uri.parse('https://example.com/campaign/summer?utm=email&id=42'),
        ),
        '/campaign/summer?utm=email&id=42',
      );
    });
  });

  group('deepLinkRouteStream', () {
    test(
      'delivers the initial (cold-start) link even when the caller only '
      'subscribes after it was captured — the actual ordering AppLinkHandler '
      'uses: await init() (which sets initialUri) completes before .listen() '
      'is ever called',
      () async {
        final initialUri = Uri.parse('https://example.com/orders/123');

        // Simulate init() having already completed and there being no live
        // events yet — exactly AppLinkHandler's real call ordering.
        final stream = deepLinkRouteStream(
          initialUri: initialUri,
          liveLinks: const Stream<Uri>.empty(),
        );

        final results = await stream.toList();

        expect(
          results,
          ['/orders/123'],
          reason:
              'A broadcast StreamController would have silently dropped '
              'this event if it had been added before subscription — this '
              'must not happen here since delivery is lazy (generator body '
              "doesn't run until someone listens).",
        );
      },
    );

    test('emits nothing extra when there is no initial link', () async {
      final results = await deepLinkRouteStream(
        initialUri: null,
        liveLinks: const Stream<Uri>.empty(),
      ).toList();

      expect(results, isEmpty);
    });

    test(
      'delivers the initial link first, then forwards live links in order',
      () async {
        final controller = StreamController<Uri>();
        final stream = deepLinkRouteStream(
          initialUri: Uri.parse('https://example.com/orders/123'),
          liveLinks: controller.stream,
        );

        final results = <String>[];
        final sub = stream.listen(results.add);

        controller.add(Uri.parse('https://example.com/orders/456'));
        controller.add(Uri.parse('https://example.com/orders/789'));
        await controller.close();
        await sub.asFuture<void>();
        await sub.cancel();

        expect(results, ['/orders/123', '/orders/456', '/orders/789']);
      },
    );

    test('forwards live links even when there is no initial link', () async {
      final controller = StreamController<Uri>();
      final stream = deepLinkRouteStream(
        initialUri: null,
        liveLinks: controller.stream,
      );

      final results = <String>[];
      final sub = stream.listen(results.add);

      controller.add(Uri.parse('https://example.com/orders/456'));
      await controller.close();
      await sub.asFuture<void>();
      await sub.cancel();

      expect(results, ['/orders/456']);
    });
  });

  group('AppLinkHandler — dispose/init race —', () {
    late _FakeAppLinksPlatform fakePlatform;
    late AppLinksPlatform originalPlatform;

    setUp(() {
      originalPlatform = AppLinksPlatform.instance;
      fakePlatform = _FakeAppLinksPlatform();
      AppLinksPlatform.instance = fakePlatform;
    });

    tearDown(() {
      AppLinksPlatform.instance = originalPlatform;
    });

    test(
      'dispose() called while init() is still awaiting getInitialLink() '
      'does not throw when init() resumes (previously: a Phoenix rebirth '
      'mid-init crashed with StateError on the closed controller)',
      () async {
        final initialLinkCompleter = Completer<Uri?>();
        fakePlatform.initialLinkCompleter = initialLinkCompleter;

        final handler = AppLinkHandler();
        final initFuture = handler.init(); // suspends on getInitialLink()

        // Dispose while init() is still suspended — the exact race.
        handler.dispose();

        // Let init() resume now that the handler has already been disposed.
        initialLinkCompleter.complete(Uri.parse('https://example.com/orders/1'));

        await expectLater(initFuture, completes);
      },
    );

    test(
      'after a dispose-during-init race, a subsequent live link event does '
      'not throw (proves no stale subscription was created post-dispose)',
      () async {
        final initialLinkCompleter = Completer<Uri?>();
        fakePlatform.initialLinkCompleter = initialLinkCompleter;

        final handler = AppLinkHandler();
        final initFuture = handler.init();
        handler.dispose();
        initialLinkCompleter.complete(null);
        await initFuture;

        // If the guard were missing, init() would have resumed and wired
        // _sub = _appLinks.uriLinkStream.listen(_controller.add, ...) onto
        // an already-closed _controller — the next emitted link would then
        // throw StateError('Cannot add event after closing') inside that
        // listen callback (an uncaught async error).
        expect(
          () => fakePlatform.emitLink(Uri.parse('https://example.com/x')),
          returnsNormally,
        );

        // Let the fake's stream event actually propagate through the event
        // loop before the test ends, so a stale listener (if the bug were
        // present) would have a chance to throw within this test's zone.
        await Future<void>.delayed(Duration.zero);
      },
    );

    test('a normal (non-racing) init() still wires the live link stream', () async {
      fakePlatform.initialLinkCompleter = Completer<Uri?>()..complete(null);

      final handler = AppLinkHandler();
      await handler.init();
      addTearDown(handler.dispose);

      final results = <String>[];
      final sub = handler.onLink.listen(results.add);
      addTearDown(sub.cancel);

      fakePlatform.emitLink(Uri.parse('https://example.com/orders/42'));
      await Future<void>.delayed(Duration.zero);

      expect(results, ['/orders/42']);
    });
  });
}
