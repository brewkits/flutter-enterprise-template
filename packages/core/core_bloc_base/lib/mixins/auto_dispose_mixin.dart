import 'dart:async';

import 'package:core_domain/logging/core_log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

mixin AutoDisposeMixin<T extends StatefulWidget> on State<T> {
  final List<Object> _disposables = [];

  R autoDispose<R extends Object>(R disposable) {
    _disposables.add(disposable);
    return disposable;
  }

  @override
  void dispose() {
    // Everything is released and super.dispose() always runs; problems are
    // reported once at the end. A failure in the middle used to stop the
    // loop (in debug, an assert inside the catch did the same), leaving the
    // rest undisposed and the State never disposed.
    final problems = <String>[];
    for (final d in _disposables) {
      final problem = _disposeOne(d);
      if (problem != null) problems.add(problem);
    }
    _disposables.clear();
    super.dispose();
    assert(problems.isEmpty, 'AutoDisposeMixin: ${problems.join('; ')}');
  }

  /// Releases [d]; returns what went wrong, or null.
  String? _disposeOne(Object d) {
    try {
      if (d is ChangeNotifier) {
        d.dispose();
      } else if (d is StreamSubscription) {
        d.cancel();
      } else if (d is Timer) {
        d.cancel();
      } else if (d is Sink) {
        d.close();
      } else {
        final disposed = _tryDispose(d) || _tryCancel(d);
        if (!disposed) {
          if (kDebugMode) {
            CoreLog.log(
              'AutoDisposeMixin: ${d.runtimeType} has no dispose/cancel/close — potential leak!',
              level: 900,
            );
          }
          return 'no dispose/cancel/close found for ${d.runtimeType}';
        }
      }
      return null;
    } on Object catch (e, stack) {
      if (kDebugMode) {
        CoreLog.log(
          'AutoDisposeMixin: Failed to dispose ${d.runtimeType}',
          error: e,
          stackTrace: stack,
          level: 1000,
        );
      }
      return 'error disposing ${d.runtimeType}: $e';
    }
  }

  bool _tryDispose(dynamic d) {
    try {
      // ignore: avoid_dynamic_calls
      d.dispose();
      return true;
    } on Exception catch (_) {
      return false;
    } on Error catch (_) {
      return false;
    }
  }

  bool _tryCancel(dynamic d) {
    try {
      // ignore: avoid_dynamic_calls
      d.cancel();
      return true;
    } on Exception catch (_) {
      return false;
    } on Error catch (_) {
      return false;
    }
  }
}
