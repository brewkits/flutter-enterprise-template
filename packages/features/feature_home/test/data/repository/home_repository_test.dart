import 'package:core_domain/core_domain.dart';
import 'package:feature_home/domain/models/home_model.dart';
import 'package:feature_home/data/remote/home_remote_data_source.dart';
import 'package:feature_home/data/repository/home_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockHomeRemoteDataSource extends Mock implements HomeRemoteDataSource {}

void main() {
  late MockHomeRemoteDataSource mockRemoteDataSource;
  late HomeRepositoryImpl repository;

  setUp(() {
    mockRemoteDataSource = MockHomeRemoteDataSource();
    repository = HomeRepositoryImpl(mockRemoteDataSource);
  });

  group('HomeRepositoryImpl', () {
    test('getHomeData returns data from remote data source', () async {
      // Arrange
      const mockData = HomeModel(
        greeting: 'Hello',
        unreadNotificationsCount: 1,
      );
      
      when(() => mockRemoteDataSource.getHomeData())
          .thenAnswer((_) async => mockData);

      // Act
      final result = await repository.getHomeData();

      // Assert
      expect(result, equals(const Result.success(mockData)));
      verify(() => mockRemoteDataSource.getHomeData()).called(1);
    });

    test('getHomeData propagates exceptions from data source', () async {
      // Arrange
      when(() => mockRemoteDataSource.getHomeData())
          .thenThrow(Exception('Network Error'));

      // Act
      final result = await repository.getHomeData();

      // Assert
      expect(
        result.when(success: (_) => false, failure: (f) => f is UnexpectedFailure),
        isTrue,
      );
    });
  });
}
