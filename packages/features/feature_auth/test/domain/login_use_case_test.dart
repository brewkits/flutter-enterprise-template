import 'package:core_domain/core_domain.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// ─── Mock ─────────────────────────────────────────────────────────────────────

class MockAuthRepository extends Mock implements IAuthRepository {}

// ─── Test helpers ─────────────────────────────────────────────────────────────

User _makeUser({int id = 1, String email = 'test@example.com'}) {
  return User(id: id, email: email);
}

// ─── Tests ────────────────────────────────────────────────────────────────────

void main() {
  late MockAuthRepository mockRepository;
  late LoginUseCase useCase;

  setUp(() {
    mockRepository = MockAuthRepository();
    useCase = LoginUseCase(mockRepository);
  });

  group('LoginUseCase —', () {
    test('returns User on successful login', () async {
      final expectedUser = _makeUser();
      when(
        () => mockRepository.loginAndGetProfile(
          email: 'test@example.com',
          password: 'password123',
        ),
      ).thenAnswer((_) async => Result.success(expectedUser));

      final result = await useCase.call(
        email: 'test@example.com',
        password: 'password123',
      );

      final user = result.when(success: (data) => data, failure: (_) => null);

      expect(user?.id, expectedUser.id);
      expect(user?.email, expectedUser.email);
      verify(
        () => mockRepository.loginAndGetProfile(
          email: 'test@example.com',
          password: 'password123',
        ),
      ).called(1);
    });

    test('returns BusinessFailure when email is empty', () async {
      final result = await useCase.call(email: '', password: 'password123');
      expect(
        result.when(success: (_) => false, failure: (f) => f is BusinessFailure),
        isTrue,
      );
      verifyNever(
        () => mockRepository.loginAndGetProfile(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });

    test('returns BusinessFailure when email is only whitespace', () async {
      final result = await useCase.call(email: '   ', password: 'password123');
      expect(
        result.when(success: (_) => false, failure: (f) => f is BusinessFailure),
        isTrue,
      );
    });

    test('returns BusinessFailure when password is empty', () async {
      final result = await useCase.call(email: 'test@example.com', password: '');
      expect(
        result.when(success: (_) => false, failure: (f) => f is BusinessFailure),
        isTrue,
      );
    });

    test('trims email whitespace before passing to repository', () async {
      final expectedUser = _makeUser();
      when(
        () => mockRepository.loginAndGetProfile(
          email: 'test@example.com',
          password: 'pass',
        ),
      ).thenAnswer((_) async => Result.success(expectedUser));

      await useCase.call(email: '  test@example.com  ', password: 'pass');

      // Verifies the email was trimmed
      verify(
        () => mockRepository.loginAndGetProfile(
          email: 'test@example.com', // trimmed
          password: 'pass',
        ),
      ).called(1);
    });

    test('checks the input with ValidationService and returns its codes, before any request', () async {
      Future<ApiCode?> codeFor(String email, String password) async =>
          (await useCase.call(email: email, password: password))
              .when(success: (_) => null, failure: (f) => f.code);

      expect(await codeFor('', 'pass'), ApiCode.emailRequired);
      expect(await codeFor('not-an-email', 'pass'), ApiCode.invalidEmail);
      expect(await codeFor('a@example.com', ''), ApiCode.passwordRequired);
      verifyNever(
        () => mockRepository.loginAndGetProfile(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });

    test('does not apply the new-password policy at sign-in', () async {
      when(
        () => mockRepository.loginAndGetProfile(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => Result.success(_makeUser()));

      // An account made under an older, weaker policy can still sign in.
      final result = await useCase.call(email: 'test@example.com', password: 'abc');
      expect(result.isSuccess, isTrue);
    });

    test('propagates repository failures', () async {
      when(
        () => mockRepository.loginAndGetProfile(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => const Result.failure(ServerFailure(message: 'Network error')));

      final result = await useCase.call(email: 'test@example.com', password: 'pass');
      expect(
        result.when(success: (_) => false, failure: (f) => f is ServerFailure),
        isTrue,
      );
    });
  });
}
