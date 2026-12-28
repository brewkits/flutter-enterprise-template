import 'dart:async';

import 'package:core_domain/logging/core_log.dart';
import 'package:core_bloc_base/mixins/cubit_auto_dispose_mixin.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_bloc_base/presentation/bloc_relay.dart';
import 'package:core_bloc_base/presentation/handle_error_ext.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_error/error_message.dart';
import 'package:core_error/failure_mapper.dart';
import 'package:core_bloc_base/presentation/app_failure_ext.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

abstract class BaseCubit<T> extends Cubit<DataState<T>>
    with
        RequestDataAndHandleErrorExtension,
        EffectRelay,
        CubitAutoDisposeMixin<DataState<T>> {
  BaseCubit() : super(DataState<T>.initial());

  BaseCubit.withInitialData(T initialData)
    : super(DataState.success(initialData));

  int _requestGeneration = 0;

  /// Orchestrates data fetching with standard state transitions (loading → success/error).
  ///
  /// Stale-response protection: if called again before a previous call completes,
  /// earlier responses are silently dropped — only the most-recent call's result
  /// updates the state.
  Future<void> requestData({
    required Future<T> Function() request,
    bool showLoading = true,
    Duration? timeout,
    Function(T)? onSuccess,
    Function(ErrorMessage)? onError,
  }) async {
    final generation = ++_requestGeneration;
    final traceId = const Uuid().v4();
    final stateBeforeLoading = state;

    final timedRequest = timeout != null
        ? () => request().timeout(
            timeout,
            onTimeout: () => throw TimeoutException(
              'Request timed out after ${timeout.inSeconds}s',
              timeout,
            ),
          )
        : request;

    await runZoned(
      () => executeRequestData<T>(
        request: timedRequest,
        showLoading: showLoading,
        onShowLoading: () {
          if (isClosed) return;
          emit(DataState<T>.loading());
        },
        onSuccess: (data) {
          if (isClosed || generation != _requestGeneration) return;
          if (onSuccess != null) {
            onSuccess.call(data);
          } else {
            emit(DataState.success(data));
          }
        },
        onError: (error) {
          if (isClosed || generation != _requestGeneration) return;
          if (onError != null) {
            onError.call(error);
          } else {
            emit(DataState.error(error));
          }
        },
        onAuthFailure: () {
          // As requestResult does: back to what the page showed before.
          if (isClosed || generation != _requestGeneration) return;
          if (showLoading && state == DataState<T>.loading()) {
            emit(stateBeforeLoading);
          }
        },
      ),
      zoneValues: {#traceId: traceId},
    );
  }

  /// Handles a [Result]-returning operation with the same state orchestration
  /// as [requestData] (loading → success/error), but without try/catch.
  ///
  /// Use for repositories that return [Result<T>] instead of throwing.
  Future<void> requestResult({
    required Future<Result<T>> Function() request,
    bool showLoading = true,
    Duration? timeout,
    Function(T)? onSuccess,
    Function(AppFailure)? onFailure,
  }) async {
    final generation = ++_requestGeneration;
    final stateBeforeLoading = state;
    if (showLoading && !isClosed) emit(DataState<T>.loading());

    Result<T> result;
    try {
      // Resolves to a Failure rather than throwing, so a timeout stays on the
      // Result path like every other error here.
      result = timeout != null
          ? await request().timeout(
              timeout,
              onTimeout: () => Result<T>.failure(const NetworkFailure()),
            )
          : await request();
    } on Object catch (e, s) {
      // A repository is meant to return a Failure, but one that throws must
      // not leave the page on its loading state forever.
      CoreLog.log(
        'requestResult: request threw instead of returning a Result',
        name: 'BaseCubit',
        level: 1000,
        error: e,
        stackTrace: s,
      );
      result = Result<T>.failure(failureFrom(e));
    }
    if (isClosed || generation != _requestGeneration) return; // stale/closed guard

    result.when(
      success: (data) {
        if (onSuccess != null) {
          onSuccess(data);
        } else {
          emit(DataState.success(data));
        }
      },
      failure: (failure) {
        if (failure is AuthFailure) {
          // Leave the loading state before handing over to the session
          // expiry flow; the page would otherwise keep spinning behind it.
          if (showLoading && state == DataState<T>.loading()) {
            emit(stateBeforeLoading);
          }
          onSessionExpired();
          return;
        }
        if (onFailure != null) {
          onFailure(failure);
        } else {
          emit(DataState.error(failure.toErrorMessage()));
        }
      },
    );
  }

  /// Executes a request for secondary data of type [R] without touching the
  /// primary `DataState<T>`.
  Future<void> requestAs<R>({
    required Future<R> Function() request,
    required void Function(R) onSuccess,
    void Function(ErrorMessage)? onError,
  }) async {
    final traceId = const Uuid().v4();

    await runZoned(
      () => executeRequestData<R>(
        request: request,
        showLoading: false,
        onSuccess: (data) {
          if (isClosed) return;
          onSuccess(data);
        },
        onError: (error) {
          if (isClosed) return;
          if (onError != null) {
            onError.call(error);
          } else {
            dispatchEffect(
              ShowToastEffect(
                message: error.message,
                type: ToastType.error,
                errorData: error,
              ),
            );
          }
        },
      ),
      zoneValues: {#traceId: traceId},
    );
  }

  void emitError({
    required String message,
    ErrorUiType? uiType,
    ApiCode? apiCode,
  }) {
    // Like every other helper here: a late call (an awaited callback that
    // finishes after the page closed) is dropped, not a StateError.
    if (isClosed) return;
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

  @override
  Future<void> close() {
    closeRelay();
    return super.close();
  }
}
