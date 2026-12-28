import 'package:feature_auth/data/repository/user_repository.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:injectable/injectable.dart';

@module
abstract class AuthPackageModule {
  // Accepts UserRepositoryImpl directly: compile-time subtype check, not a
  // runtime cast. If the impl ever drops an interface, `melos run gen` fails.
  @lazySingleton
  IAuthRepository authRepository(UserRepositoryImpl repo) => repo;

  @lazySingleton
  IUserRepository userRepository(UserRepositoryImpl repo) => repo;

  /// None; an integration replaces it (`flutter_base_social_login`).
  @lazySingleton
  SocialSignInProviders get socialSignInProviders => const SocialSignInProviders([]);

  /// None; `flutter_base_purchases` replaces it.
  @lazySingleton
  IStoreSubscription get storeSubscription => const NoStoreSubscription();

  @injectable
  LogoutUseCase logoutUseCase(IAuthRepository repo, DeviceRepository devices) =>
      LogoutUseCase(repo, devices);

  @injectable
  DeleteAccountUseCase deleteAccountUseCase(IAuthRepository repo, DeviceRepository devices) =>
      DeleteAccountUseCase(repo, devices);
  // No UserRepository (abstract class) alias — all callers must use the ISP
  // interfaces (IAuthRepository / IUserRepository). This prevents accidental
  // di.get<UserRepository>() calls that bypass interface segregation.
}
