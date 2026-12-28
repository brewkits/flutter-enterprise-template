import 'dart:async';

import 'package:core_domain/logging/core_log.dart';
import 'package:core_bloc_base/presentation/app_failure_ext.dart';
import 'package:core_domain/result/app_failure.dart';
import 'package:core_error/api_exception.dart';
import 'package:core_error/error_message.dart';
import 'package:core_error/failure_mapper.dart';

/// A mixin that provides standardized request execution and error handling.
///
/// Unauthorized session teardown is delegated via [onSessionExpired] so Core
/// does not import AuthenticationCubit or any feature-layer class.
///
/// Uses `CoreLog` for internal diagnostics — no Firebase dependency,
/// keeping core_bloc_base free of heavy infrastructure packages.
mixin RequestDataAndHandleErrorExtension {
  /// Called when a request is rejected with [UnauthorizedException].
  void onSessionExpired() {}

  Future<void> executeRequestData<R>({
    required Future<R> Function() request,
    bool showLoading = true,
    Function()? onShowLoading,
    Function(R)? onSuccess,
    Function(ErrorMessage)? onError,
    void Function()? onAuthFailure,
  }) async {
    try {
      if (showLoading) {
        onShowLoading?.call();
      }
      final data = await request();
      onSuccess?.call(data);
    } on Object catch (e) {
      // Errors (a TypeError from a bad JSON cast) are caught too: they used
      // to escape and leave the page on its loading state.
      if (failureFrom(e) is AuthFailure) {
        // Lets the caller leave its loading state first: neither onSuccess
        // nor onError runs, and the page would keep spinning behind the
        // session-expired flow.
        onAuthFailure?.call();
        onSessionExpired();
      } else {
        onError?.call(getErrorMessage(e));
      }
    }
  }

  /// Maps anything a request throws to what the page shows, through the
  /// same `failureFrom` the repositories use, so both paths agree.
  ErrorMessage getErrorMessage(Object e) {
    final failure = failureFrom(e);
    if (failure is UnexpectedFailure) {
      CoreLog.log('[Error] Unexpected error: $e', level: 1000);
    }
    return failure.toErrorMessage();
  }

  ErrorMessage getErrorMessageFromApi(ApiException apiException) =>
      getErrorMessage(apiException);
}
