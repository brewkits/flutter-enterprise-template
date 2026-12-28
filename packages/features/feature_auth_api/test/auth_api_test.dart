import 'package:core_domain/core_domain.dart';
import 'package:feature_auth_api/domain/repositories/i_auth_repository.dart';
import 'package:feature_auth_api/domain/use_cases/login_use_case.dart';
import 'package:feature_auth_api/domain/use_cases/logout_use_case.dart';
import 'package:feature_auth_api/src/models/user.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuth extends Mock implements IAuthRepository {}

class _MockDevices extends Mock implements DeviceRepository {}

void main() {
  group('User', () {
    test('round-trips through JSON with the API field names', () {
      final json = {
        'id': 7,
        'first_name': 'Alice',
        'last_name': 'Nguyen',
        'email': 'alice@example.com',
        'avatar_path': '/a.png',
      };
      final user = User.fromJson(json);
      expect(user.firstName, 'Alice');
      expect(user.toJson()['first_name'], 'Alice');
      expect(user.toJson()['avatar_path'], '/a.png');
    });

    test('toCoreUser prefers the full name, else first and last', () {
      expect(User(id: 1, name: 'Alice N').toCoreUser().name, 'Alice N');
      expect(User(id: 1, firstName: 'Alice', lastName: 'Nguyen').toCoreUser().name, 'Alice Nguyen');
      expect(User(id: 1, lastName: 'Nguyen').toCoreUser().name, 'Nguyen');
    });
  });

  group('LoginUseCase', () {
    late _MockAuth auth;
    setUp(() => auth = _MockAuth());

    test('refuses an empty email or password without calling the server', () async {
      final login = LoginUseCase(auth);

      AppFailure? f(Result<User> r) => r.when(success: (_) => null, failure: (e) => e);
      expect(f(await login(email: '  ', password: 'x'))!.code, ApiCode.emailRequired);
      expect(f(await login(email: 'a@example.com', password: ''))!.code, ApiCode.passwordRequired);
      verifyZeroInteractions(auth);
    });

    test('trims the email before sending it', () async {
      when(
        () => auth.loginAndGetProfile(email: any(named: 'email'), password: any(named: 'password')),
      ).thenAnswer((_) async => Result.success(User(id: 1)));

      await LoginUseCase(auth)(email: '  a@example.com ', password: 'pw');

      verify(() => auth.loginAndGetProfile(email: 'a@example.com', password: 'pw')).called(1);
    });
  });

  group('LogoutUseCase', () {
    test('still logs out locally when the device token cannot be removed', () async {
      final auth = _MockAuth();
      final devices = _MockDevices();
      when(devices.unregisterDeviceToken).thenThrow(Exception('offline'));
      when(auth.logout).thenAnswer((_) async => const Result.success(null));

      final result = await LogoutUseCase(auth, devices)();

      expect(result.isSuccess, isTrue);
      verify(auth.logout).called(1);
    });
  });
}
