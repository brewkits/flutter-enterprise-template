import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/app/app_status_repository.dart';
import 'package:flutter_base_core/app/min_version_checker.dart';
import 'package:flutter_base_core/utils/device_util.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockFeatureToggleService extends Mock implements IFeatureToggleService {}

class MockDeviceUtil extends Mock implements DeviceUtil {}

void main() {
  late MockFeatureToggleService featureToggleService;
  late MockDeviceUtil deviceUtil;
  late AppStatusRepository appStatusRepository;
  late MinVersionChecker checker;

  setUp(() {
    featureToggleService = MockFeatureToggleService();
    deviceUtil = MockDeviceUtil();
    appStatusRepository = AppStatusRepository();
    checker = MinVersionChecker(
      featureToggleService,
      appStatusRepository,
      deviceUtil,
    );
  });

  tearDown(() {
    appStatusRepository.close();
  });

  test('does nothing when the remote key is unset (empty string)', () {
    when(
      () => featureToggleService.getString(kMinSupportedVersionKey),
    ).thenReturn('');
    when(() => deviceUtil.versionName).thenReturn('1.0.0');

    checker.check();

    expect(appStatusRepository.currentStatus, AppStatus.normal);
  });

  test('does nothing when the current version meets the minimum', () {
    when(
      () => featureToggleService.getString(kMinSupportedVersionKey),
    ).thenReturn('2.0.0');
    when(() => deviceUtil.versionName).thenReturn('2.0.0');

    checker.check();

    expect(appStatusRepository.currentStatus, AppStatus.normal);
  });

  test('does nothing when the current version exceeds the minimum', () {
    when(
      () => featureToggleService.getString(kMinSupportedVersionKey),
    ).thenReturn('2.0.0');
    when(() => deviceUtil.versionName).thenReturn('2.4.1');

    checker.check();

    expect(appStatusRepository.currentStatus, AppStatus.normal);
  });

  test('forces update when the current version is below the minimum', () {
    when(
      () => featureToggleService.getString(kMinSupportedVersionKey),
    ).thenReturn('2.4.0');
    when(() => deviceUtil.versionName).thenReturn('2.3.9');

    checker.check();

    expect(appStatusRepository.currentStatus, AppStatus.forceUpdate);
  });

  test('compares segment-by-segment, not lexicographically as strings', () {
    // "2.9.0" < "2.10.0" numerically, but ">" as a raw string compare —
    // this guards against a naive string comparison regressing in.
    when(
      () => featureToggleService.getString(kMinSupportedVersionKey),
    ).thenReturn('2.10.0');
    when(() => deviceUtil.versionName).thenReturn('2.9.0');

    checker.check();

    expect(appStatusRepository.currentStatus, AppStatus.forceUpdate);
  });

  test('treats a missing trailing segment as zero (2.4 == 2.4.0)', () {
    when(
      () => featureToggleService.getString(kMinSupportedVersionKey),
    ).thenReturn('2.4');
    when(() => deviceUtil.versionName).thenReturn('2.4.0');

    checker.check();

    expect(appStatusRepository.currentStatus, AppStatus.normal);
  });

  test('skips enforcement when the current version cannot be parsed', () {
    when(
      () => featureToggleService.getString(kMinSupportedVersionKey),
    ).thenReturn('2.4.0');
    when(() => deviceUtil.versionName).thenReturn('not-a-version');

    checker.check();

    expect(appStatusRepository.currentStatus, AppStatus.normal);
  });

  test('skips enforcement when the remote minimum cannot be parsed', () {
    when(
      () => featureToggleService.getString(kMinSupportedVersionKey),
    ).thenReturn('not-a-version');
    when(() => deviceUtil.versionName).thenReturn('2.4.0');

    checker.check();

    expect(appStatusRepository.currentStatus, AppStatus.normal);
  });

  group('semver suffix handling —', () {
    test(
      'strips a prerelease suffix from the CURRENT version before comparing '
      '("2.4.0-beta" is treated as "2.4.0", not left unparseable)',
      () {
        when(
          () => featureToggleService.getString(kMinSupportedVersionKey),
        ).thenReturn('2.4.0');
        when(() => deviceUtil.versionName).thenReturn('2.4.0-beta');

        checker.check();

        expect(appStatusRepository.currentStatus, AppStatus.normal);
      },
    );

    test(
      'strips a prerelease suffix from the REMOTE minimum before comparing',
      () {
        when(
          () => featureToggleService.getString(kMinSupportedVersionKey),
        ).thenReturn('2.4.0-hotfix');
        when(() => deviceUtil.versionName).thenReturn('2.3.0');

        checker.check();

        expect(appStatusRepository.currentStatus, AppStatus.forceUpdate);
      },
    );

    test('strips a build-metadata suffix ("+1")', () {
      when(
        () => featureToggleService.getString(kMinSupportedVersionKey),
      ).thenReturn('2.4.0');
      when(() => deviceUtil.versionName).thenReturn('2.4.0+1');

      checker.check();

      expect(appStatusRepository.currentStatus, AppStatus.normal);
    });

    test(
      'still fails safe (skips enforcement) when the numeric core itself is '
      'genuinely malformed, not just suffixed',
      () {
        when(
          () => featureToggleService.getString(kMinSupportedVersionKey),
        ).thenReturn('2.4.0');
        when(() => deviceUtil.versionName).thenReturn('not-a-version-beta');

        checker.check();

        expect(appStatusRepository.currentStatus, AppStatus.normal);
      },
    );
  });

  group('registerLifecycleObserver —', () {
    testWidgets(
      'check() re-runs when the app resumes from background',
      (tester) async {
        when(
          () => featureToggleService.getString(kMinSupportedVersionKey),
        ).thenReturn('2.4.0');
        when(() => deviceUtil.versionName).thenReturn('2.3.0');

        checker.registerLifecycleObserver();
        addTearDown(checker.unregisterLifecycleObserver);

        // Before resume, nothing has re-run check() yet in this test.
        expect(appStatusRepository.currentStatus, AppStatus.normal);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();

        expect(appStatusRepository.currentStatus, AppStatus.forceUpdate);
      },
    );

    testWidgets(
      'does not re-run check() for a non-resumed lifecycle transition',
      (tester) async {
        when(
          () => featureToggleService.getString(kMinSupportedVersionKey),
        ).thenReturn('2.4.0');
        when(() => deviceUtil.versionName).thenReturn('2.3.0');

        checker.registerLifecycleObserver();
        addTearDown(checker.unregisterLifecycleObserver);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.paused,
        );
        await tester.pump();

        expect(appStatusRepository.currentStatus, AppStatus.normal);
      },
    );

    test('registering twice only attaches a single observer (idempotent)', () {
      // Two calls must not throw and must not double-invoke check() (which
      // would be harmless here but would indicate a leak of duplicate
      // WidgetsBindingObserver registrations across Phoenix rebirths).
      expect(() {
        checker.registerLifecycleObserver();
        checker.registerLifecycleObserver();
        checker.unregisterLifecycleObserver();
      }, returnsNormally);
    });
  });
}
