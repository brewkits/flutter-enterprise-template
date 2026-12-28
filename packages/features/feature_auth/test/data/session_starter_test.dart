import 'package:core_domain/core_domain.dart';
import 'package:core_domain/services/i_app_integrity_service.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:feature_auth/data/repository/user_repository.dart';
import 'package:feature_auth/data/session_starter.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Repository extends Mock implements UserRepositoryImpl {}

class _Integrity extends Mock implements IAppIntegrityService {}

class _Devices extends Mock implements DeviceRepository {}

/// The way in for an app's own sign-in. The whole path that works is in
/// examples/shop_app and examples/news_app.
void main() {
  const session = NewSession(userId: 7, accessToken: 'a', refreshToken: 'r');
  late _Repository repository;
  late _Integrity integrity;
  late AuthenticationCubit authentication;
  late SessionStarter starter;

  setUpAll(() => registerFallbackValue(session));
  setUp(() {
    repository = _Repository();
    integrity = _Integrity();
    authentication = AuthenticationCubit(SessionRepository(TokenCache()));
    starter = SessionStarter(repository, authentication, integrity, _Devices());
  });
  tearDown(() => authentication.close());

  test('a device that fails the integrity check gets no session', () async {
    when(integrity.performFullIntegrityCheck).thenAnswer((_) async => false);

    final result = await starter.start(session);

    expect(
      result.when(success: (_) => null, failure: (f) => f.code),
      ApiCode.integrityCheckFailed,
    );
    verifyNever(() => repository.openSession(any()));
    expect(authentication.state, isNot(isA<AuthenticatedState>()));
  });

  test('a session that could not be opened signs nobody in', () async {
    when(integrity.performFullIntegrityCheck).thenAnswer((_) async => true);
    when(() => repository.openSession(any())).thenAnswer((_) async => const Result.failure(NetworkFailure()));

    final result = await starter.start(session);

    expect(result.when(success: (_) => null, failure: (f) => f), isA<NetworkFailure>());
    expect(authentication.state, isNot(isA<AuthenticatedState>()));
  });
}
