import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:flutter_base_core/services/analytics_service.dart';
import 'package:flutter_base_core/services/experiment_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockFeatureToggleService extends Mock implements IFeatureToggleService {}

class MockAnalyticsService extends Mock implements AnalyticsService {}

void main() {
  late MockFeatureToggleService featureToggleService;
  late MockAnalyticsService analyticsService;
  late ExperimentService service;

  setUp(() {
    featureToggleService = MockFeatureToggleService();
    analyticsService = MockAnalyticsService();
    service = ExperimentService(featureToggleService, analyticsService);

    when(
      () => analyticsService.logFeatureEvent(any(), params: any(named: 'params')),
    ).thenAnswer((_) async {});
  });

  test('returns the remote value when set', () {
    when(
      () => featureToggleService.getString('checkout_flow_v2'),
    ).thenReturn('variant_b');

    expect(service.variant('checkout_flow_v2'), 'variant_b');
  });

  test('falls back to the default variant when unset', () {
    when(
      () => featureToggleService.getString('checkout_flow_v2'),
    ).thenReturn('');

    expect(service.variant('checkout_flow_v2'), ExperimentService.defaultVariant);
  });

  test('logs an exposure event on first read', () {
    when(
      () => featureToggleService.getString('checkout_flow_v2'),
    ).thenReturn('variant_b');

    service.variant('checkout_flow_v2');

    verify(
      () => analyticsService.logFeatureEvent(
        'experiment_exposure',
        params: {'experiment_key': 'checkout_flow_v2', 'variant': 'variant_b'},
      ),
    ).called(1);
  });

  test('does not log a duplicate exposure for repeated reads of the same experiment', () {
    when(
      () => featureToggleService.getString('checkout_flow_v2'),
    ).thenReturn('variant_b');

    service.variant('checkout_flow_v2');
    service.variant('checkout_flow_v2');
    service.variant('checkout_flow_v2');

    verify(
      () => analyticsService.logFeatureEvent(any(), params: any(named: 'params')),
    ).called(1);
  });

  test('logs exposure separately for different experiments', () {
    when(
      () => featureToggleService.getString('checkout_flow_v2'),
    ).thenReturn('variant_b');
    when(
      () => featureToggleService.getString('onboarding_v3'),
    ).thenReturn('variant_a');

    service.variant('checkout_flow_v2');
    service.variant('onboarding_v3');

    verify(
      () => analyticsService.logFeatureEvent(any(), params: any(named: 'params')),
    ).called(2);
  });

  test(
    'logs a new exposure when the resolved variant for a key changes '
    'mid-session (e.g. a live Remote Config push) — analytics must reflect '
    'what the user was actually served, not just their first-observed variant',
    () {
      when(
        () => featureToggleService.getString('checkout_flow_v2'),
      ).thenReturn('variant_a');
      service.variant('checkout_flow_v2');

      when(
        () => featureToggleService.getString('checkout_flow_v2'),
      ).thenReturn('variant_b');
      final second = service.variant('checkout_flow_v2');

      expect(second, 'variant_b');
      verify(
        () => analyticsService.logFeatureEvent(
          'experiment_exposure',
          params: {'experiment_key': 'checkout_flow_v2', 'variant': 'variant_a'},
        ),
      ).called(1);
      verify(
        () => analyticsService.logFeatureEvent(
          'experiment_exposure',
          params: {'experiment_key': 'checkout_flow_v2', 'variant': 'variant_b'},
        ),
      ).called(1);
    },
  );

  test(
    'logs again if the variant flips back to a value logged two reads ago '
    '(A → B → A) — only the immediately-preceding read is tracked, not '
    'full history, which keeps the implementation simple: each read still '
    'accurately reflects what the user was served at that moment',
    () {
      when(
        () => featureToggleService.getString('checkout_flow_v2'),
      ).thenReturn('variant_a');
      service.variant('checkout_flow_v2');

      when(
        () => featureToggleService.getString('checkout_flow_v2'),
      ).thenReturn('variant_b');
      service.variant('checkout_flow_v2');

      when(
        () => featureToggleService.getString('checkout_flow_v2'),
      ).thenReturn('variant_a');
      service.variant('checkout_flow_v2');

      verify(
        () => analyticsService.logFeatureEvent(
          'experiment_exposure',
          params: {'experiment_key': 'checkout_flow_v2', 'variant': 'variant_a'},
        ),
      ).called(2);
      verify(
        () => analyticsService.logFeatureEvent(
          'experiment_exposure',
          params: {'experiment_key': 'checkout_flow_v2', 'variant': 'variant_b'},
        ),
      ).called(1);
    },
  );
}
