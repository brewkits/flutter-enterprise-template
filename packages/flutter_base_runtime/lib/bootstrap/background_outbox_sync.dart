import 'dart:async';

/// Runs one outbox sync in the headless isolate that `native_workmanager`
/// starts when the OS fires the background task.
///
/// That isolate shares nothing with the app's main isolate: `main()` never ran
/// there, so the compile-time environment, DI and logging all have to be set
/// up again, in this order. Every step is passed in so the order and the
/// error handling can be tested without a device.
///
/// Returns `true` when the sync ran and `false` when any step failed, so the
/// OS reschedules the task. It never throws: an error escaping a background
/// callback is lost, and an `Error` (such as the `StateError` thrown when the
/// environment is read before it is set) is not an `Exception`, so an
/// `on Exception` catch would let it through.
Future<bool> runHeadlessOutboxSync({
  required FutureOr<void> Function() configureEnvironment,
  required Future<void> Function() setupDependencies,
  required Future<void> Function() processOutbox,
  FutureOr<void> Function(Object error, StackTrace stack)? reportError,
}) async {
  try {
    await configureEnvironment();
    await setupDependencies();
    await processOutbox();
    return true;
  } on Object catch (error, stack) {
    try {
      await reportError?.call(error, stack);
    } on Object catch (_) {
      // Reporting must never turn a failed sync into a crash.
    }
    return false;
  }
}
