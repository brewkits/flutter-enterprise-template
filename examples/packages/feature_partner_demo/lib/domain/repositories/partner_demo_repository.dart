import 'package:core_domain/core_domain.dart';
import 'package:feature_partner_demo/domain/models/partner_demo_data.dart';

/// Implemented by the data layer (PartnerDemoRepositoryImpl).
abstract class PartnerDemoRepository {
  Future<Result<PartnerDemoData>> getDemoData();
}
