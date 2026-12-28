import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/infrastructure/performance/rum_service.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:get_it/get_it.dart';

/// Navigator observer that automatically adds breadcrumbs for screen transitions.
class RumNavigatorObserver extends NavigatorObserver {
  /// Measuring navigation must never break it: with no [RumService]
  /// registered (a lean setup, a test) nothing is reported, and a failing
  /// one is logged instead of throwing inside the Navigator.
  void _report(FutureOr<void> Function(RumService rum) report) {
    if (!GetIt.I.isRegistered<RumService>()) return;
    try {
      final result = report(GetIt.I<RumService>());
      if (result is Future<void>) {
        unawaited(result.catchError((Object e) => Log.w('RumNavigatorObserver: $e')));
      }
    } on Object catch (e) {
      Log.w('RumNavigatorObserver: $e');
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _logNavigation('push', route.settings.name);
    if (route.settings.name != null) {
      _report((rum) => rum.startScreenTrace(route.settings.name!));
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _logNavigation(
      'pop',
      previousRoute?.settings.name,
      from: route.settings.name,
    );
    if (route.settings.name != null) {
      _report((rum) => rum.stopScreenTrace(route.settings.name!));
    }
    if (previousRoute?.settings.name != null) {
      _report((rum) => rum.startScreenTrace(previousRoute!.settings.name!));
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _logNavigation(
      'replace',
      newRoute?.settings.name,
      from: oldRoute?.settings.name,
    );
    if (oldRoute?.settings.name != null) {
      _report((rum) => rum.stopScreenTrace(oldRoute!.settings.name!));
    }
    if (newRoute?.settings.name != null) {
      _report((rum) => rum.startScreenTrace(newRoute!.settings.name!));
    }
  }

  void _logNavigation(String type, String? to, {String? from}) {
    if (to == null) return;

    _report(
      (rum) => rum.addBreadcrumb(
        'navigation',
        'Screen transition: $type',
        data: {
          'to': to,
          ...?from != null ? {'from': from} : null,
        },
      ),
    );
  }
}
