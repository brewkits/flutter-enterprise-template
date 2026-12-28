import 'dart:async';

import 'package:core_bloc_base/mixins/cubit_auto_dispose_mixin.dart';
import 'package:core_bloc_base/presentation/base_cubit.dart' show BaseCubit;
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_bloc_base/presentation/bloc_relay.dart';
import 'package:core_bloc_base/presentation/handle_error_ext.dart';
import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_domain/constants/enum/toast_type.dart';
import 'package:core_error/error_message.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// [BaseBloc] is the event-driven counterpart to [BaseCubit].
///
/// Choose [BaseBloc] when you need `bloc_concurrency` transformers
/// (`droppable`, `restartable`, `sequential`) or per-action observability.
/// For everything else — fetch-and-display, forms, profile — use [BaseCubit].
abstract class BaseBloc<Event, T> extends Bloc<Event, DataState<T>>
    with
        RequestDataAndHandleErrorExtension,
        EffectRelay,
        CubitAutoDisposeMixin<DataState<T>> {
  BaseBloc() : super(DataState<T>.initial());

  BaseBloc.withInitialData(T initialData)
    : super(DataState.success(initialData));

  void emitErrorTo(
    Emitter<DataState<T>> emit, {
    required String message,
    ErrorUiType? uiType,
    ApiCode? apiCode,
  }) {
    emit(
      DataState.error(
        ErrorMessage(
          message: message,
          apiCode: apiCode,
          uiType: uiType ?? ErrorUiType.toast,
        ),
      ),
    );
  }

  void showToast({
    required String message,
    ToastType type = ToastType.info,
    Duration? duration,
  }) {
    dispatchEffect(
      ShowToastEffect(message: message, type: type, duration: duration),
    );
  }

  void dispatchDialogEffect({
    required String message,
    String title = '',
    ErrorUiType? type,
  }) {
    dispatchEffect(
      ShowDialogEffect(message: message, title: title, type: type),
    );
  }

  void navigateTo(String route, {dynamic arguments, bool replacement = false}) {
    dispatchEffect(
      NavigationEffect(
        route: route,
        arguments: arguments,
        replacement: replacement,
      ),
    );
  }

  void pop([dynamic result]) {
    dispatchEffect(PopEffect(result: result));
  }

  @override
  void onSessionExpired() {
    dispatchEffect(const SessionExpiredEffect());
  }

  /// Runs [request] inside a Bloc event handler's [Emitter].
  ///
  /// This is the [BaseBloc] equivalent of [BaseCubit.requestData], adapted for
  /// the [Emitter] API. Using the emitter (rather than `this.emit`) lets
  /// `restartable()` / `droppable()` transformers cancel in-flight handlers safely.
  Future<void> requestDataInHandler({
    required Emitter<DataState<T>> emit,
    required Future<T> Function() request,
    bool showLoading = true,
    void Function(T)? onSuccess,
    void Function(ErrorMessage)? onError,
  }) async {
    final stateBeforeLoading = state;
    await executeRequestData<T>(
      request: request,
      showLoading: showLoading,
      onShowLoading: () {
        if (showLoading) emit(DataState<T>.loading());
      },
      onAuthFailure: () => _leaveLoading(emit, showLoading, stateBeforeLoading),
      onSuccess: (data) {
        if (onSuccess != null) {
          onSuccess(data);
        } else {
          emit(DataState.success(data));
        }
      },
      onError: (error) {
        if (onError != null) {
          onError(error);
        } else {
          emit(DataState.error(error));
        }
      },
    );
  }

  /// On an expired session neither onSuccess nor onError runs: go back to
  /// what the page showed before the loading state, so it does not keep
  /// spinning behind the session-expired flow.
  void _leaveLoading(
    Emitter<DataState<T>> emit,
    bool showLoading,
    DataState<T> stateBeforeLoading,
  ) {
    if (showLoading && !emit.isDone && state.maybeWhen(loading: () => true, orElse: () => false)) {
      emit(stateBeforeLoading);
    }
  }

  /// Variant of [requestDataInHandler] for secondary data of type [R].
  Future<void> requestAsInHandler<R>({
    required Emitter<DataState<T>> emit,
    required Future<R> Function() request,
    required void Function(R) onSuccess,
    bool showLoading = true,
    void Function(ErrorMessage)? onError,
  }) async {
    final stateBeforeLoading = state;
    await executeRequestData<R>(
      request: request,
      showLoading: showLoading,
      onShowLoading: () {
        if (showLoading) emit(DataState<T>.loading());
      },
      onAuthFailure: () => _leaveLoading(emit, showLoading, stateBeforeLoading),
      onSuccess: onSuccess,
      onError: (error) {
        if (onError != null) {
          onError(error);
        } else {
          emit(DataState.error(error));
        }
      },
    );
  }

  @override
  Future<void> close() {
    closeRelay();
    return super.close();
  }
}
