import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:feature_home/domain/models/home_model.dart';
import 'package:feature_home/domain/use_cases/get_home_data_use_case.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_bloc_base/presentation/app_failure_ext.dart';
import 'package:core_bloc_base/presentation/bloc_relay.dart' show EffectRelay, ShowToastEffect;
import 'package:core_domain/constants/enum/toast_type.dart';
import 'package:core_domain/router/app_page_route.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:injectable/injectable.dart';

@injectable
class HomeCubit extends BaseCubit<HomeModel> {
  HomeCubit(
    this._authenticationCubit,
    this._getHomeDataUseCase,
  ) : super();

  final AuthenticationCubit _authenticationCubit;
  final GetHomeDataUseCase _getHomeDataUseCase;

  bool get isAuthenticated => _authenticationCubit.state is AuthenticatedState;

  /// Loads the home data. Returns when the request has finished, so
  /// pull-to-refresh keeps its spinner until the new data (or error) is in.
  Future<void> fetchHomeData() {
    return requestResult(
      request: _getHomeDataUseCase.call,
    );
  }

  /// Pull to refresh. With data on screen it stays there while the request
  /// runs (no skeleton under the refresh spinner), and a failure is a toast
  /// rather than replacing the page with an error. With nothing shown yet
  /// it loads like the first time.
  Future<void> refresh() {
    final showing = state.maybeWhen(success: (_) => true, orElse: () => false);
    if (!showing) return fetchHomeData();
    return requestResult(
      request: _getHomeDataUseCase.call,
      showLoading: false,
      onFailure: (failure) => dispatchEffect(
        ShowToastEffect(
          message: '',
          type: ToastType.error,
          errorData: failure.toErrorMessage(),
        ),
      ),
    );
  }

  void reset() {
    emit(const DataState.initial());
  }

  /// All navigation from Home goes through [EffectRelay] so the Page has zero
  /// routing knowledge — it just calls the Cubit method and the effect system
  /// handles the actual push.
  void openSettings() => navigateTo(AppPageRoute.settings);

  /// Opens a route registered by the app through a home shortcut.
  void openRoute(String route) => navigateTo(route);
}
