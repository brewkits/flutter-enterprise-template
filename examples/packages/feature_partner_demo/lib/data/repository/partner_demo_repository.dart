import 'package:core_domain/core_domain.dart';
import 'package:core_network_api/base_repository.dart';
import 'package:feature_partner_demo/domain/models/partner_demo_data.dart';
import 'package:feature_partner_demo/data/remote/partner_demo_remote_data_source.dart';
import 'package:feature_partner_demo/domain/repositories/partner_demo_repository.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: PartnerDemoRepository)
class PartnerDemoRepositoryImpl extends BaseRepository
    implements PartnerDemoRepository {
  PartnerDemoRepositoryImpl(this._remoteDataSource);

  final PartnerDemoRemoteDataSource _remoteDataSource;

  @override
  Future<Result<PartnerDemoData>> getDemoData() {
    return executeApi(_remoteDataSource.fetchTodo);
  }
}
