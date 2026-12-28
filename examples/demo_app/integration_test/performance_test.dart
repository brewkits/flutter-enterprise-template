import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_base_demo_app/main.dart' as app;
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:flutter_base_ui/components/input_text_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Frame times and memory of the demo while someone uses it. Run by
/// tools/measure_performance.sh in profile mode, which checks the numbers.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    // Draw whenever the app wants to, as without a test.
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('moving through the app', (tester) async {
    HttpOverrides.global = null;
    final server = await MockServer.start(port: 8787);
    addTearDown(server.close);
    final onFlutterError = FlutterError.onError;
    final errorWidgetBuilder = ErrorWidget.builder;
    void restore() {
      FlutterError.onError = onFlutterError;
      ErrorWidget.builder = errorWidgetBuilder;
    }

    addTearDown(restore);

    Future<void> wait(int milliseconds) => tester.pump(Duration(milliseconds: milliseconds));
    Future<void> shown(Finder f) async {
      for (var i = 0; i < 300 && f.evaluate().isEmpty; i++) {
        await wait(100);
        restore();
      }
      final onScreen = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).nonNulls.take(25).join(' | ');
      expect(f, findsWidgets, reason: 'On screen: $onScreen');
    }

    Future<void> tap(Finder f) async {
      await shown(f);
      // Let sheets and page transitions finish.
      await wait(600);
      await tester.ensureVisible(f.last);
      await wait(200);
      await tester.tap(f.last);
      await wait(500);
    }

    // Without this the phone's own keyboard empties the fields again.
    tester.testTextInput.register();
    addTearDown(tester.testTextInput.unregister);
    app.main();
    await tap(find.text('Allow all'));
    await shown(find.byKey(const Key('login.submit')));
    await tester.enterText(find.byType(InputTextField).first, 'alice@example.com');
    await tester.enterText(find.byType(InputTextField).last, 'password123');
    await tap(find.byKey(const Key('login.submit')));
    await tap(find.text('Quầy'));
    await tap(find.byKey(const Key('quay.openShift')));
    await shown(find.byKey(const Key('quay.item.tra_dao')));
    await tap(find.byType(BackButtonIcon));

    final frames = <FrameTiming>[];
    binding.addTimingsCallback(frames.addAll);
    for (var round = 0; round < 5; round++) {
      await tap(find.text('Quầy'));
      for (final item in ['tra_dao', 'nuoc_mia', 'tra_dao']) {
        await tap(find.byKey(Key('quay.item.$item')));
      }
      await tap(find.byKey(const Key('quay.charge')));
      await tap(find.byKey(const Key('quay.confirmPay')));
      await tap(find.byKey(const Key('quay.newSale')));
      await tap(find.byKey(const Key('quay.orders')));
      await tester.fling(find.byType(Scrollable).first, const Offset(0, -600), 2000);
      await wait(800);
      await tap(find.byType(BackButtonIcon));
      await tap(find.byType(BackButtonIcon));
    }
    await wait(1000);
    binding.removeTimingsCallback(frames.addAll);
    expect(server.shop.orders, hasLength(5));

    double at(double part, Duration Function(FrameTiming) of) {
      final sorted = [for (final f in frames) of(f).inMicroseconds / 1000]..sort();
      return sorted[((sorted.length - 1) * part).round()];
    }

    final budget = 1000 / PlatformDispatcher.instance.views.first.display.refreshRate;
    final late = frames.where((f) {
      return f.buildDuration.inMicroseconds / 1000 > budget || f.rasterDuration.inMicroseconds / 1000 > budget;
    });
    binding.reportData = {
      'frames': frames.length,
      'frame_budget_ms': budget,
      'build_p90_ms': at(.9, (f) => f.buildDuration),
      'build_p99_ms': at(.99, (f) => f.buildDuration),
      'raster_p90_ms': at(.9, (f) => f.rasterDuration),
      'raster_p99_ms': at(.99, (f) => f.rasterDuration),
      'late_percent': 100 * late.length / frames.length,
      'memory_mb': ProcessInfo.currentRss / 1048576,
    };
  });
}
