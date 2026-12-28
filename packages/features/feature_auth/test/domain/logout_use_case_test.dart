import 'package:core_domain/core_domain.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements IAuthRepository {}

class MockDeviceRepository extends Mock implements DeviceRepository {}

void main() {
  late MockAuthRepository authRepository;
  late MockDeviceRepository deviceRepository;
  late LogoutUseCase useCase;

  setUp(() {
    authRepository = MockAuthRepository();
    deviceRepository = MockDeviceRepository();
    useCase = LogoutUseCase(authRepository, deviceRepository);
    when(() => authRepository.logout())
        .thenAnswer((_) async => const Result<void>.success(null));
  });

  group('LogoutUseCase —', () {
    test('unregisters the device token BEFORE clearing local auth data',
        () async {
      when(() => deviceRepository.unregisterDeviceToken())
          .thenAnswer((_) async {});

      final result = await useCase();

      expect(result.isSuccess, isTrue);
      verifyInOrder([
        () => deviceRepository.unregisterDeviceToken(),
        () => authRepository.logout(),
      ]);
    });

    test('a failing token unregister must not block local logout', () async {
      when(() => deviceRepository.unregisterDeviceToken())
          .thenThrow(Exception('push backend down'));

      final result = await useCase();

      expect(result.isSuccess, isTrue);
      verify(() => authRepository.logout()).called(1);
    });

    test('propagates a failure from the repository logout', () async {
      when(() => deviceRepository.unregisterDeviceToken())
          .thenAnswer((_) async {});
      when(() => authRepository.logout()).thenAnswer(
        (_) async => const Result<void>.failure(ServerFailure(message: 'boom')),
      );

      final result = await useCase();

      expect(result.isFailure, isTrue);
    });
  });
}
