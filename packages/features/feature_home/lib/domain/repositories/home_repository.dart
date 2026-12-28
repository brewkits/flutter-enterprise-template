import 'package:core_domain/core_domain.dart';
import 'package:feature_home/domain/models/home_model.dart';

/// What the home screen needs from wherever its data lives. The data layer
/// implements it (HomeRepositoryImpl); domain/ never depends on data/.
abstract class HomeRepository {
  Future<Result<HomeModel>> getHomeData();
}
