import 'package:core_domain/core_domain.dart';
import 'package:feature_partner_demo/domain/models/partner_demo_data.dart';
import 'package:feature_partner_demo/domain/repositories/partner_demo_repository.dart';
import 'package:injectable/injectable.dart';

@injectable
class GetPartnerDemoDataUseCase {
  const GetPartnerDemoDataUseCase(this._repository);

  final PartnerDemoRepository _repository;

  Future<Result<PartnerDemoData>> call() {
    return _repository.getDemoData();
  }
}
