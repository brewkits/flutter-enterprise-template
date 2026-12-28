import 'dart:async';

import 'package:core_domain/logging/core_log.dart';
import 'package:core_bloc_base/mixins/disposable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

// ignore: invalid_use_of_internal_member
mixin CubitAutoDisposeMixin<T> on BlocBase<T> {
  final List<Object> _disposables = [];

  R autoDispose<R extends Object>(R disposable) {
    _disposables.add(disposable);
    return disposable;
  }

  @override
  Future<void> close() async {
    for (final d in _disposables) {
      _disposeOne(d);
    }
    _disposables.clear();
    return super.close();
  }

  void _disposeOne(Object d) {
    try {
      if (d is Disposable) {
        d.dispose();
      } else if (d is StreamSubscription) {
        d.cancel();
      } else if (d is Timer) {
        d.cancel();
      } else if (d is Sink) {
        d.close();
      } else if (d is BlocBase) {
        d.close();
      } else {
        final disposed = _tryDispose(d) || _tryCancel(d);
        if (!disposed && kDebugMode) {
          CoreLog.log(
            'CubitAutoDisposeMixin: ${d.runtimeType} has no dispose/cancel/close — potential leak!',
            level: 900,
          );
        }
      }
    } on Object catch (e, stack) {
      // Errors as well as Exceptions (a double dispose throws a
      // FlutterError): one failing resource used to stop the loop, leaving
      // the rest undisposed and the cubit itself never closed.
      if (kDebugMode) {
        CoreLog.log(
          'CubitAutoDisposeMixin: Failed to dispose ${d.runtimeType}',
          error: e,
          stackTrace: stack,
          level: 1000,
        );
      }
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
