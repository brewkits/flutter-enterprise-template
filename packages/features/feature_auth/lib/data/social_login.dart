import 'package:core_domain/core_domain.dart';
import 'package:feature_auth/data/repository/user_repository.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: ISocialLogin)
class SocialLogin implements ISocialLogin {
  SocialLogin(this._providers, this._repository);

  final SocialSignInProviders _providers;
  final UserRepositoryImpl _repository;

  @override
  Future<List<SocialSignIn>> available() async {
    final usable = await Future.wait(_providers.all.map(_isAvailable));
    return [
      for (final (i, provider) in _providers.all.indexed)
        if (usable[i]) provider,
    ];
  }

  Future<bool> _isAvailable(SocialSignIn provider) async {
    try {
      return await provider.isAvailable();
    } on Object catch (e) {
      // One broken provider must not take the others' buttons away.
      Log.w('SocialLogin: ${provider.id} is not available', error: e);
      return false;
    }
  }

  @override
  Future<Result<User>> signIn(SocialCredential credential) => _repository.loginWithSocialCredential(credential);
}
