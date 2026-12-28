import 'package:core_domain/services/i_performance_service.dart';
import 'package:flutter_base_core/infrastructure/analytics/i_analytics_service.dart';
import 'package:flutter_base_core/infrastructure/performance/rum_service.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

class _Trace implements PerformanceTrace {
  final attributes = <String, String>{};
  final metrics = <String, int>{};
  bool stopped = false;

  @override
  void putAttribute(String key, String value) => attributes[key] = value;
  @override
  void incrementMetric(String name, int value) => metrics[name] = value;
  @override
  Future<void> stop() async => stopped = true;
}

class _Performance implements IPerformanceService {
  final traces = <String, _Trace>{};
  bool broken = false;

  @override
  PerformanceTrace startTrace(String name) => broken ? throw StateError('no') : traces[name] = _Trace();
}

void main() {
  late RumService rum;
  late _Performance performance;
  late RecordingAnalyticsService analytics;

  setUp(() async {
    await GetIt.I.reset();
    rum = RumService();
    performance = _Performance();
    analytics = RecordingAnalyticsService();
  });
  tearDown(GetIt.I.reset);

  void register() => GetIt.I
    ..registerSingleton<IPerformanceService>(performance)
    ..registerSingleton<IAnalyticsService>(analytics);

  test('time to interactive is measured once and reported', () async {
    register();
    rum
      ..startTTI()
      ..startTTI();
    await rum.stopTTI(screenName: 'home');
    await rum.stopTTI(screenName: 'later');

    expect(rum.ttiMs, isNotNull);
    expect(analytics.events, ['tti_measured']);
    expect(analytics.parameters.single!['screen'], 'home');
    final trace = performance.traces['app_startup_tti']!;
    expect(trace.attributes, {'screen': 'home'});
    expect(trace.stopped, isTrue);
  });

  test('works with nothing registered, and a stop without a start is ignored', () async {
    await rum.stopTTI();
    expect(rum.ttiMs, isNull);
    await rum.stopTTI(manualTTI: const Duration(milliseconds: 420));
    expect(rum.ttiMs, 420);
    await rum.startScreenTrace('home');
    await rum.stopScreenTrace('home');
  });

  test('screens are traced under a name the backend accepts', () async {
    register();
    await rum.startScreenTrace('/orders/new-order');
    expect(performance.traces.keys, ['screen__orders_new_order']);
    await rum.stopScreenTrace('/orders/new-order');
    expect(performance.traces.values.single.stopped, isTrue);

    performance.broken = true;
    await rum.startScreenTrace('broken');
  });

  test('keeps the last 50 breadcrumbs', () {
    for (var i = 0; i < 60; i++) {
      rum.addBreadcrumb('nav', '$i', data: {'i': i});
    }
    final trail = rum.getBreadcrumbTrail();
    expect(trail, hasLength(50));
    expect((trail.first.message, trail.last.message), ('10', '59'));
  });
}
