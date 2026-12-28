import 'package:core_domain/core_domain.dart';
import 'package:feature_home/domain/models/home_model.dart';
import 'package:feature_home/domain/repositories/home_repository.dart';
import 'package:injectable/injectable.dart';

@injectable
class GetHomeDataUseCase {
  const GetHomeDataUseCase(this._repository);

  final HomeRepository _repository;

  Future<Result<HomeModel>> call() {
    return _repository.getHomeData();
  }
}
