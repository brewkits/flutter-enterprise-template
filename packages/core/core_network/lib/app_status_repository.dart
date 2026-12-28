import 'dart:async';

import 'package:injectable/injectable.dart';

/// Global application status.
enum AppStatus {
  normal,
  maintenance,
  forceUpdate,
}

/// A reactive repository that manages global application status.
///
/// Replaces the legacy SystemMaintenanceEvent.
@lazySingleton
class AppStatusRepository {
  final _controller = StreamController<AppStatus>.broadcast();

  AppStatus _currentStatus = AppStatus.normal;

  /// Current app status stream.
  Stream<AppStatus> get status => _controller.stream;

  /// Synchronously-readable current status — needed by GoRouter's `redirect`
  /// callback, which cannot await the [status] stream.
  AppStatus get currentStatus => _currentStatus;

  /// Update the current app status.
  void updateStatus(AppStatus status) {
    _currentStatus = status;
    if (!_controller.isClosed) {
      _controller.add(status);
    }
  }

  /// Close the repository stream controller.
  @disposeMethod
  void close() {
    _controller.close();
  }
}
