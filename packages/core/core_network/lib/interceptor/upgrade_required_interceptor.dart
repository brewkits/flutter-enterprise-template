import 'dart:io';

import 'package:core_network/app_status_repository.dart';
import 'package:core_network/interceptor/api_host.dart';
import 'package:core_utils/log_util.dart';
import 'package:dio/dio.dart';

/// Turns the API's `426 Upgrade Required` into [AppStatus.forceUpdate]: the
/// router then shows the update screen on whatever page the user is.
///
/// A backend can stop supporting a release at once, from the `X-App-Version`
/// every request carries, without waiting for Remote Config
/// (`MinVersionChecker`) to be fetched. Writes refused this way are not lost:
/// `OfflineWriteInterceptor` queues them and `OutboxSyncWorker` keeps them,
/// for the updated app to send.
///
/// It runs first in the chain: an interceptor before it that resolves the
/// error (the outbox, the offline cache) would hide it from this one.
class UpgradeRequiredInterceptor extends Interceptor {
  UpgradeRequiredInterceptor(this._appStatus);

  final AppStatusRepository _appStatus;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response?.statusCode == HttpStatus.upgradeRequired &&
        // Only the app's own API decides that this release is too old: a
        // CDN or partner host answering 426 says nothing about the app.
        isApiHostRequest(err.requestOptions) &&
        _appStatus.currentStatus != AppStatus.forceUpdate) {
      Log.w('UpgradeRequiredInterceptor: the API no longer supports this version; asking for an update');
      _appStatus.updateStatus(AppStatus.forceUpdate);
    }
    handler.next(err);
  }
}
