import 'package:core_network_api/base_remote_data_source.dart';
import 'package:feature_home/domain/models/home_model.dart';
import 'package:injectable/injectable.dart';

abstract class HomeRemoteDataSource {
  Future<HomeModel> getHomeData();
}

/// Goes through [BaseRemoteDataSource] like every other feature, so the
/// `{data, error}` envelope is unwrapped and a failed call becomes an
/// `ApiException` with a code the page can translate. Calling Dio directly
/// put Dio's own English error text on the home screen.
@LazySingleton(as: HomeRemoteDataSource)
class HomeRemoteDataSourceImpl extends BaseRemoteDataSource
    implements HomeRemoteDataSource {
  HomeRemoteDataSourceImpl(super.restClient);

  static const path = '/v1/home';

  @override
  Future<HomeModel> getHomeData() async {
    final result = await get(path);
    final data = result.data;
    return HomeModel.fromJson(
      data is Map<String, dynamic> ? data : <String, dynamic>{},
    );
  }
}
