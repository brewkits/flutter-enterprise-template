import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_domain/services/i_performance_service.dart';
import 'package:feature_partner_demo/domain/models/partner_demo_data.dart';
import 'package:feature_partner_demo/domain/use_cases/get_partner_demo_data_use_case.dart';
import 'package:injectable/injectable.dart';

@injectable
class PartnerDemoCubit extends BaseCubit<PartnerDemoData> {
  PartnerDemoCubit(this._getPartnerDemoData, this._performanceService)
    : super();

  final GetPartnerDemoDataUseCase _getPartnerDemoData;
  final IPerformanceService _performanceService;

  /// Fetches partner data through the use case, recording latency via
  /// [IPerformanceService].
  ///
  /// The try/finally guarantees the trace is stopped on the failure path too.
  /// It is cleanup, not error handling — the use case returns
  /// `Result.failure` rather than throwing, so nothing is being swallowed here.
  Future<void> fetchDemoData() async {
    final trace = _performanceService.startTrace('partner_demo_fetch');
    trace.putAttribute('feature', 'partner_demo');
    try {
      await requestResult(
        request: _getPartnerDemoData.call,
        onSuccess: (data) {
          trace.incrementMetric('response_size_bytes', 150);
          emit(DataState.success(data));
        },
      );
    } finally {
      await trace.stop();
    }
  }
}
