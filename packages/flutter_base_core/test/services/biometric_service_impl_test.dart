import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_base_core/services/biometric_service_impl.dart';
import 'package:flutter_base_core/services/biometric_vault.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:mocktail/mocktail.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockLocalStorage extends Mock implements LocalStorage {}

class MockLocalAuthPlatform extends Mock
    with MockPlatformInterfaceMixin
    implements LocalAuthPlatform {}

class FakeVault implements BiometricVault {
  String? secret;

  /// Thrown by the next read or write.
  Exception? refusal;

  @override
  bool writePrompts = false;

  @override
  Future<String?> read({required String title, required String cancelLabel}) async {
    if (refusal case final e?) throw e;
    return secret;
  }

  @override
  Future<void> write(String secret, {required String title, required String cancelLabel}) async {
    if (refusal case final e?) throw e;
    this.secret = secret;
  }

  @override
  Future<void> delete() async => secret = null;
}

void main() {
  late MockLocalStorage mockLocalStorage;
  late MockLocalAuthPlatform mockPlatform;
  late BiometricServiceImpl service;
  late FakeVault vault;

  setUpAll(() {
    registerFallbackValue(const AuthenticationOptions());
    registerFallbackValue(<AuthMessages>[]);
  });

  setUp(() {
    mockLocalStorage = MockLocalStorage();
    mockPlatform = MockLocalAuthPlatform();
    LocalAuthPlatform.instance = mockPlatform;
    vault = FakeVault();
    service = BiometricServiceImpl(mockLocalStorage, vault);

    when(
      () => mockLocalStorage.delete(StorageKey.biometricEnrollment),
    ).thenAnswer((_) async {});
  });

  group('BiometricServiceImpl.authenticate — LocalAuthException mapping —', () {
    test(
      'temporaryLockout throws BiometricLockedOutException',
      () async {
        when(
          () => mockPlatform.authenticate(
            localizedReason: any(named: 'localizedReason'),
            authMessages: any(named: 'authMessages'),
            options: any(named: 'options'),
          ),
        ).thenThrow(
          const LocalAuthException(code: LocalAuthExceptionCode.temporaryLockout),
        );

        await expectLater(
          () => service.authenticate(localizedReason: 'test'),
          throwsA(isA<BiometricLockedOutException>()),
        );
        verifyNever(() => mockLocalStorage.delete(StorageKey.biometricEnrollment));
      },
    );

    test(
      'biometricLockout throws BiometricLockedOutException',
      () async {
        when(
          () => mockPlatform.authenticate(
            localizedReason: any(named: 'localizedReason'),
            authMessages: any(named: 'authMessages'),
            options: any(named: 'options'),
          ),
        ).thenThrow(
          const LocalAuthException(code: LocalAuthExceptionCode.biometricLockout),
        );

        await expectLater(
          () => service.authenticate(localizedReason: 'test'),
          throwsA(isA<BiometricLockedOutException>()),
        );
      },
    );

    test(
      'noBiometricsEnrolled throws BiometricEnrollmentChangedException and keeps '
      'the stored login, which still locks the session at the next start',
      () async {
        when(
          () => mockPlatform.authenticate(
            localizedReason: any(named: 'localizedReason'),
            authMessages: any(named: 'authMessages'),
            options: any(named: 'options'),
          ),
        ).thenThrow(
          const LocalAuthException(
            code: LocalAuthExceptionCode.noBiometricsEnrolled,
          ),
        );

        await expectLater(
          () => service.authenticate(localizedReason: 'test'),
          throwsA(isA<BiometricEnrollmentChangedException>()),
        );

        verifyNever(() => mockLocalStorage.delete(StorageKey.biometricEnrollment));
      },
    );

    test(
      'an unmapped LocalAuthExceptionCode falls through to false, not a crash '
      '(the enum is documented as non-exhaustive)',
      () async {
        when(
          () => mockPlatform.authenticate(
            localizedReason: any(named: 'localizedReason'),
            authMessages: any(named: 'authMessages'),
            options: any(named: 'options'),
          ),
        ).thenThrow(
          const LocalAuthException(code: LocalAuthExceptionCode.userCanceled),
        );

        final result = await service.authenticate(localizedReason: 'test');

        expect(result, isFalse);
        verifyNever(() => mockLocalStorage.delete(StorageKey.biometricEnrollment));
      },
    );

    test('a successful authentication returns true', () async {
      when(
        () => mockPlatform.authenticate(
          localizedReason: any(named: 'localizedReason'),
          authMessages: any(named: 'authMessages'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async => true);

      final result = await service.authenticate(localizedReason: 'test');

      expect(result, isTrue);
    });
  });

  group('BiometricServiceImpl — the stored login —', () {
    const alice = BiometricEnrollment(id: 'enrollment-1', accountId: 'user:1');
    late InMemoryLocalStorage storage;

    setUp(() {
      storage = InMemoryLocalStorage();
      service = BiometricServiceImpl(storage, vault);
    });

    void answerPrompt({required bool passes}) => when(
      () => mockPlatform.authenticate(
        localizedReason: any(named: 'localizedReason'),
        authMessages: any(named: 'authMessages'),
        options: any(named: 'options'),
      ),
    ).thenAnswer((_) async => passes);

    test('saves behind a check, and never puts the token in ordinary storage', () async {
      answerPrompt(passes: true);
      await service.saveToken('secret-token', enrollment: alice);

      expect(await service.enrollment(), alice);
      expect(storage.values.toString(), isNot(contains('secret-token')));
      expect(await service.loadToken(), 'secret-token');
    });

    test('a failed check stores nothing', () async {
      answerPrompt(passes: false);
      await expectLater(
        service.saveToken('secret-token', enrollment: alice),
        throwsA(isA<BiometricCancelledException>()),
      );
      expect(vault.secret, isNull);
      expect(await service.hasToken(), isFalse);
    });

    test('where writing prompts by itself, the user is asked once', () async {
      vault.writePrompts = true;
      await service.saveToken('secret-token', enrollment: alice);
      expect(await service.hasToken(), isTrue);
      verifyNever(
        () => mockPlatform.authenticate(
          localizedReason: any(named: 'localizedReason'),
          authMessages: any(named: 'authMessages'),
          options: any(named: 'options'),
        ),
      );
    });

    test('nothing stored: null, without a prompt', () async {
      vault.refusal = Exception('must not be asked');
      expect(await service.loadToken(), isNull);
    });

    test('a token the system dropped is reported as changed biometrics, and the session it locked ends', () async {
      vault.writePrompts = true;
      await service.saveToken('secret-token', enrollment: alice);
      await storage.write(StorageKey.userInfo, '{"id": 1}');
      await storage.write(StorageKey.userRefreshToken, 'refresh');
      vault.secret = null;

      await expectLater(service.loadToken(), throwsA(isA<BiometricEnrollmentChangedException>()));
      expect(await service.hasToken(), isFalse);
      expect(storage.values, isNot(contains(StorageKey.userInfo)));
      expect(storage.values, isNot(contains(StorageKey.userRefreshToken)));
    });

    test('a cancelled or locked-out read keeps the login for next time', () async {
      vault.writePrompts = true;
      await service.saveToken('secret-token', enrollment: alice);
      for (final refusal in const [BiometricCancelledException(), BiometricLockedOutException('x')]) {
        vault.refusal = refusal;
        await expectLater(service.loadToken(), throwsA(refusal));
      }
      vault.refusal = null;
      expect(await service.loadToken(), 'secret-token');
    });

    test('an unreadable record counts as none', () {
      expect(BiometricEnrollment.decode('not json'), isNull);
      expect(BiometricEnrollment.decode('{"id": 1}'), isNull);
      expect(BiometricEnrollment.decode(''), isNull);
    });
  });
}
