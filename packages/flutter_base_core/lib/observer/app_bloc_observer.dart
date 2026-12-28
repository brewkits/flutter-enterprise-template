import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/telemetry/leak_tracker.dart';
import 'package:flutter_base_core/telemetry/slow_intent_monitor.dart';
import 'package:flutter_base_core/telemetry/state_size_reporter.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Global [BlocObserver] that logs BLoC/Cubit lifecycle events.
///
/// ## Why this matters
/// One of BLoC's headline features over raw state management is full
/// **traceability**: every state transition is observable in one place.
/// Without a [BlocObserver], BLoC has no advantage over Cubit in terms of
/// debuggability. With it, you can answer:
///   - "Which event triggered this crash?"
///   - "Why did the screen show loading state twice?"
///   - "Is this Cubit leaking (created but never closed)?"
///
/// ## Setup (in main.dart, before runApp)
/// ```dart
/// Bloc.observer = AppBlocObserver();
/// ```
///
/// ## Production behaviour
/// - [onCreate] / [onClose]: always logged (low-volume, useful for leak detection)
/// - [onEvent] / [onChange] / [onTransition]: debug mode only
/// - [onError]: always logged + recorded to Firebase Crashlytics
class AppBlocObserver extends BlocObserver {
  AppBlocObserver();

  final LeakTracker _leakTracker = LeakTracker();
  final SlowIntentMonitor _slowIntentMonitor = SlowIntentMonitor();

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void onCreate(BlocBase<dynamic> bloc) {
    super.onCreate(bloc);
    Log.d('🟢 [BlocObserver] CREATE  ${bloc.runtimeType}');
  }

  @override
  void onClose(BlocBase<dynamic> bloc) {
    super.onClose(bloc);
    Log.d('🔴 [BlocObserver] CLOSE   ${bloc.runtimeType}');
    _leakTracker.watch(bloc, bloc.runtimeType.toString());
  }

  // ── Events (Bloc only) ────────────────────────────────────────────────────

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    if (kDebugMode) {
      Log.d(
        '📨 [BlocObserver] EVENT   ${bloc.runtimeType}\n'
        '   └─ $event',
      );
    }
  }

  // ── State changes ─────────────────────────────────────────────────────────

  @override
  void onChange(BlocBase<dynamic> bloc, Change<dynamic> change) {
    _slowIntentMonitor.startTiming(bloc.hashCode);
    super.onChange(bloc, change);

    if (kDebugMode) {
      Log.d(
        '🔄 [BlocObserver] CHANGE  ${bloc.runtimeType}\n'
        '   ├─ prev: ${change.currentState.runtimeType}\n'
        '   └─ next: ${change.nextState.runtimeType}',
      );
    }

    // Telemetry: Check state size to prevent Jank
    StateSizeReporter.checkStateSize(
      bloc.runtimeType.toString(),
      change.nextState,
    );

    _slowIntentMonitor.endTiming(
      bloc.hashCode,
      'State Emission for ${bloc.runtimeType}',
    );
  }

  @override
  void onTransition(
    Bloc<dynamic, dynamic> bloc,
    Transition<dynamic, dynamic> transition,
  ) {
    super.onTransition(bloc, transition);
    if (kDebugMode) {
      Log.d(
        '⚡ [BlocObserver] TRANSITION  ${bloc.runtimeType}\n'
        '   ├─ event: ${transition.event.runtimeType}\n'
        '   ├─ prev:  ${transition.currentState.runtimeType}\n'
        '   └─ next:  ${transition.nextState.runtimeType}',
      );
    }
  }

  // ── Errors ────────────────────────────────────────────────────────────────

  /// Called whenever an unhandled error is thrown inside a Bloc/Cubit.
  ///
  /// Always recorded — even in release builds — because an error here means
  /// a state emission failed, which is almost always a serious bug.
  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    super.onError(bloc, error, stackTrace);
    Log.e(
      '❌ [BlocObserver] ERROR in ${bloc.runtimeType}',
      error: error,
      stackTrace: stackTrace,
    );
  }
}
