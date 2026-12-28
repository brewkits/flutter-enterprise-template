import 'package:core_domain/core_domain.dart';
import 'package:core_network_api/base_repository.dart';
import 'package:feature_home/data/remote/home_remote_data_source.dart';
import 'package:feature_home/domain/models/home_model.dart';
import 'package:feature_home/domain/repositories/home_repository.dart';
import 'package:injectable/injectable.dart';

// The interface moved to domain/; this path keeps exporting it so existing
// imports keep working.
export 'package:feature_home/domain/repositories/home_repository.dart' show HomeRepository;

@LazySingleton(as: HomeRepository)
class HomeRepositoryImpl extends BaseRepository implements HomeRepository {
  HomeRepositoryImpl(this._remoteDataSource);

  final HomeRemoteDataSource _remoteDataSource;

  @override
  Future<Result<HomeModel>> getHomeData() async {
    return executeApi(_remoteDataSource.getHomeData);
  }
}
