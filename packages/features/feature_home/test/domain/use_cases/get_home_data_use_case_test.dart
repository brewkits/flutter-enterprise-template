import 'package:core_domain/core_domain.dart';
import 'package:feature_home/domain/models/home_model.dart';
import 'package:feature_home/domain/repositories/home_repository.dart';
import 'package:feature_home/domain/use_cases/get_home_data_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockHomeRepository extends Mock implements HomeRepository {}

void main() {
  late MockHomeRepository mockRepository;
  late GetHomeDataUseCase useCase;

  setUp(() {
    mockRepository = MockHomeRepository();
    useCase = GetHomeDataUseCase(mockRepository);
  });

  group('GetHomeDataUseCase', () {
    test('calls getHomeData from repository and returns data', () async {
      // Arrange
      const mockData = HomeModel(
        greeting: 'Hi there',
        unreadNotificationsCount: 3,
      );
      
      when(() => mockRepository.getHomeData())
          .thenAnswer((_) async => const Result.success(mockData));

      // Act
      final result = await useCase();

      // Assert
      expect(result, equals(const Result.success(mockData)));
      verify(() => mockRepository.getHomeData()).called(1);
    });
  });
}
