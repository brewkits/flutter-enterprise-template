import 'dart:async';

import 'package:core_domain/logging/core_log.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:injectable/injectable.dart';

/// Possible authentication statuses for the application.
enum AuthenticationStatus {
  unknown,
  authenticated,
  unauthenticated,
}

/// Reactive repository that manages the user's authentication session.
///
/// Single Source of Truth for auth status. Emits on the [status] stream
/// whenever the session is invalidated or restored.
@lazySingleton
class SessionRepository {
  SessionRepository(this._tokenCache);

  final TokenCache _tokenCache;
  final _controller = StreamController<AuthenticationStatus>.broadcast();

  /// Current authentication status stream.
  Stream<AuthenticationStatus> get status => _controller.stream;

  /// Update the current authentication status.
  void updateStatus(AuthenticationStatus status) {
    if (!_controller.isClosed) {
      _controller.add(status);
    }
  }

  final List<Future<void> Function()> _sessionEndCleanups = [];
  Future<void> _cleanupChain = Future<void>.value();

  /// Registers work that runs every time a session ends through
  /// [invalidate], such as deleting the stored tokens and the cached API
  /// responses. Registered once, when the network layer is set up.
  ///
  /// Without it a session that the server ended (a `SessionExpiredEffect`)
  /// only lost its in-memory token: the stored tokens and user stayed, and
  /// the next app start signed the user straight back in.
  void onSessionEnd(Future<void> Function() cleanup) =>
      _sessionEndCleanups.add(cleanup);

  /// Completes when the cleanup of every session ended so far has run.
  Future<void> get sessionEndSettled => _cleanupChain;

  /// Ends the session (e.g. on 401 error or user logout): evicts the access
  /// token from [TokenCache], reports [AuthenticationStatus.unauthenticated]
  /// and runs the [onSessionEnd] cleanups.
  void invalidate() {
    _tokenCache.invalidate();
    updateStatus(AuthenticationStatus.unauthenticated);
    _cleanupChain = _cleanupChain.then((_) => _runCleanups());
  }

  Future<void> _runCleanups() async {
    for (final cleanup in List.of(_sessionEndCleanups)) {
      // A login that already started the next session keeps its data.
      if (!_tokenCache.isSessionEnded) return;
      try {
        await cleanup();
      } on Object catch (e, s) {
        CoreLog.log(
          'SessionRepository: a session-end cleanup failed',
          name: 'SessionRepository',
          level: 1000,
          error: e,
          stackTrace: s,
        );
      }
    }
  }

  @disposeMethod
  void close() {
    _controller.close();
  }
}
