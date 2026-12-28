import 'package:core_domain/core_domain.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockUserRepository extends Mock implements IUserRepository {}

void main() {
  late MockUserRepository repository;
  late GetCurrentUserUseCase useCase;

  setUp(() {
    repository = MockUserRepository();
    useCase = GetCurrentUserUseCase(repository);
  });

  group('GetCurrentUserUseCase —', () {
    test('returns the user provided by the repository', () async {
      final user = User(id: 7, email: 'a@b.com');
      when(() => repository.getCurrentUser())
          .thenAnswer((_) async => Result<User?>.success(user));

      final result = await useCase();

      expect(result.getOrThrow(), user);
      verify(() => repository.getCurrentUser()).called(1);
    });

    test('returns success(null) when nobody is signed in', () async {
      when(() => repository.getCurrentUser())
          .thenAnswer((_) async => const Result<User?>.success(null));

      final result = await useCase();

      expect(result.isSuccess, isTrue);
      expect(result.getOrThrow(), isNull);
    });

    test('propagates repository failures unchanged', () async {
      when(() => repository.getCurrentUser()).thenAnswer(
        (_) async => const Result<User?>.failure(ServerFailure(message: 'offline')),
      );

      final result = await useCase();

      expect(result.isFailure, isTrue);
    });
  });
}
