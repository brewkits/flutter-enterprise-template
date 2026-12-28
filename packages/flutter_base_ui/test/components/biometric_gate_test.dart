import 'package:flutter/material.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_base_ui/components/biometric_gate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockBiometricService extends Mock implements IBiometricService {}

void main() {
  late MockBiometricService mockService;

  setUp(() {
    mockService = MockBiometricService();
  });

  Widget wrap(Widget child, {Locale? locale}) => MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );

  testWidgets('shows locked state (not the child) before unlocking', (
    tester,
  ) async {
    when(() => mockService.isAvailable()).thenAnswer((_) async => true);

    await tester.pumpWidget(
      wrap(
        BiometricGate(
          reason: 'Confirm it is you',
          biometricService: mockService,
          child: const Text('secret balance'),
        ),
      ),
    );

    expect(find.text('secret balance'), findsNothing);
    expect(find.text('Authenticate to view this content'), findsOneWidget);
  });

  testWidgets('reveals child after successful authentication', (
    tester,
  ) async {
    when(() => mockService.isAvailable()).thenAnswer((_) async => true);
    when(
      () => mockService.authenticate(localizedReason: any(named: 'localizedReason')),
    ).thenAnswer((_) async => true);

    await tester.pumpWidget(
      wrap(
        BiometricGate(
          reason: 'Confirm it is you',
          biometricService: mockService,
          child: const Text('secret balance'),
        ),
      ),
    );

    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();

    expect(find.text('secret balance'), findsOneWidget);
  });

  testWidgets('stays locked and shows an error after failed authentication', (
    tester,
  ) async {
    when(() => mockService.isAvailable()).thenAnswer((_) async => true);
    when(
      () => mockService.authenticate(localizedReason: any(named: 'localizedReason')),
    ).thenAnswer((_) async => false);

    await tester.pumpWidget(
      wrap(
        BiometricGate(
          reason: 'Confirm it is you',
          biometricService: mockService,
          child: const Text('secret balance'),
        ),
      ),
    );

    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();

    expect(find.text('secret balance'), findsNothing);
    expect(find.text('Authentication failed. Try again.'), findsOneWidget);
  });

  testWidgets('degrades open when no biometrics are available on the device', (
    tester,
  ) async {
    when(() => mockService.isAvailable()).thenAnswer((_) async => false);

    await tester.pumpWidget(
      wrap(
        BiometricGate(
          reason: 'Confirm it is you',
          biometricService: mockService,
          child: const Text('secret balance'),
        ),
      ),
    );

    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();

    expect(find.text('secret balance'), findsOneWidget);
    verifyNever(
      () => mockService.authenticate(
        localizedReason: any(named: 'localizedReason'),
      ),
    );
  });

  testWidgets("a lock-out is explained in the user's language, not with the raw exception", (
    tester,
  ) async {
    when(() => mockService.isAvailable()).thenAnswer((_) async => true);
    when(
      () => mockService.authenticate(localizedReason: any(named: 'localizedReason')),
    ).thenThrow(const BiometricLockedOutException('Too many attempts'));

    await tester.pumpWidget(
      wrap(
        BiometricGate(
          reason: 'Confirm it is you',
          biometricService: mockService,
          child: const Text('secret balance'),
        ),
      ),
    );

    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();

    expect(find.text('secret balance'), findsNothing);
    expect(find.text('Too many attempts. Use your password, or try again later.'), findsOneWidget);
    expect(find.text('Too many attempts'), findsNothing);
  });

  testWidgets('a sensitive gate can stay locked when the device has no biometrics', (
    tester,
  ) async {
    when(() => mockService.isAvailable()).thenAnswer((_) async => false);

    await tester.pumpWidget(
      wrap(
        BiometricGate(
          reason: 'Confirm it is you',
          biometricService: mockService,
          openWhenUnavailable: false,
          child: const Text('secret balance'),
        ),
      ),
    );

    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();

    expect(find.text('secret balance'), findsNothing);
    expect(find.text('Biometrics are not set up on this device.'), findsOneWidget);
  });

  testWidgets('labels and messages follow the app language', (tester) async {
    when(() => mockService.isAvailable()).thenAnswer((_) async => true);
    when(
      () => mockService.authenticate(localizedReason: any(named: 'localizedReason')),
    ).thenAnswer((_) async => false);

    await tester.pumpWidget(
      wrap(
        BiometricGate(
          reason: 'Confirm it is you',
          biometricService: mockService,
          child: const Text('secret balance'),
        ),
        locale: const Locale('vi'),
      ),
    );
    await tester.tap(find.text('Mở khoá'));
    await tester.pumpAndSettle();

    expect(find.text('Xác thực để xem nội dung này'), findsOneWidget);
    expect(find.text('Xác thực không thành công. Bạn thử lại nhé.'), findsOneWidget);
  });

  testWidgets(
    'does not get stuck when the service throws a plain Exception '
    '(not a BiometricException) — a narrower catch would leave the '
    'unlock button permanently disabled',
    (tester) async {
      when(() => mockService.isAvailable()).thenAnswer((_) async => true);
      when(
        () => mockService.authenticate(localizedReason: any(named: 'localizedReason')),
      ).thenThrow(Exception('unexpected platform failure'));

      await tester.pumpWidget(
        wrap(
          BiometricGate(
            reason: 'Confirm it is you',
            biometricService: mockService,
            child: const Text('secret balance'),
          ),
        ),
      );

      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();

      expect(find.text('secret balance'), findsNothing);
      expect(find.textContaining('unexpected platform failure'), findsNothing);
      expect(find.text('Authentication failed. Try again.'), findsOneWidget);
      // The unlock button must be re-enabled (not stuck in _checking=true).
      final unlockButton = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Unlock'),
      );
      expect(unlockButton.onPressed, isNotNull);
    },
  );

  testWidgets(
    'isAvailable() throwing a plain Exception (not just authenticate()) '
    'is also handled without getting stuck',
    (tester) async {
      when(
        () => mockService.isAvailable(),
      ).thenThrow(Exception('platform check failed'));

      await tester.pumpWidget(
        wrap(
          BiometricGate(
            reason: 'Confirm it is you',
            biometricService: mockService,
            child: const Text('secret balance'),
          ),
        ),
      );

      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();

      expect(find.text('secret balance'), findsNothing);
      final unlockButton = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Unlock'),
      );
      expect(unlockButton.onPressed, isNotNull);
    },
  );
}
