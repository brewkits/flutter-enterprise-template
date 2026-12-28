import 'package:core_network/outbox_sync_worker.dart';
import 'package:core_utils/log_util.dart';
import 'package:native_workmanager/native_workmanager.dart';

/// Background sync bridge — uses [native_workmanager] to trigger outbox
/// synchronization even after the user kills the app.
///
/// ## How it works
///
/// 1. [initialize] registers a `DartWorker` callback (`_outboxSyncCallback`)
///    that the OS can invoke without a running Flutter app.
/// 2. [registerPeriodicSync] schedules a recurring task (every 15 minutes)
///    constrained to network availability.
/// 3. When the OS fires the task, `native_workmanager` boots a headless
///    Dart isolate, runs the callback, and the callback invokes
///    [OutboxSyncWorker.processOutbox] to flush any pending items.
///
/// ## Zero-Engine Fallback
///
/// For simple HTTP-only outbox items, consider using `NativeWorker.httpSync`
/// or `NativeWorker.httpRequest` directly — they run in pure Kotlin/Swift
/// with ~2MB RAM overhead and no Dart isolate boot cost. The `DartWorker`
/// approach here is used because outbox processing requires Drift DB access
/// and the full interceptor chain (HMAC, idempotency, retry).
///
/// ## Integration
///
/// Called once during app bootstrap:
/// ```dart
/// // In app_bootstrap.dart, after DI setup:
/// await BackgroundSyncScheduler.initialize(_outboxSyncCallback);
/// await BackgroundSyncScheduler.registerPeriodicSync();
/// ```
class BackgroundSyncScheduler {
  BackgroundSyncScheduler._();

  static const _callbackId = 'outbox_sync';
  static const _periodicTaskId = 'periodic_outbox_sync';

  /// Initializes `native_workmanager` and registers the Dart worker callback.
  ///
  /// Must be called once at app startup, after `WidgetsFlutterBinding` is
  /// initialized but before scheduling tasks.
  static Future<void> initialize(Future<bool> Function(Map<String, dynamic>?) callback) async {
    await NativeWorkManager.initialize(
      // Given here, not with registerDartWorker afterwards: only initialize
      // hands native code the entry point it starts a background engine
      // with. Registered later, every background run on Android failed with
      // "Callback handle not set", in a running app as well as a killed one.
      dartWorkers: {_callbackId: callback},
      // The outbox worker cannot run without plugins in the background
      // engine: it reads the database key and tokens through
      // flutter_secure_storage, finds the database through path_provider,
      // checks connectivity_plus and reports to Firebase. With the package
      // default (false) every background run failed at DI setup with a
      // MissingPluginException, so nothing was ever synced.
      //
      // The cost, per native_workmanager's docs, is roughly 10-20 MB of RAM
      // while the task runs. A leaner alternative is to keep this false and
      // register only those plugins natively through
      // NativeWorkmanagerPlugin.setPluginRegistrantCallback (Android: in the
      // Application class, not MainActivity, which does not run when the OS
      // wakes a killed app).
      registerPlugins: true,
    );

    Log.d('BackgroundSyncScheduler: initialized and callback registered');
  }

  /// Schedules a periodic background task that syncs the outbox every ~15 minutes.
  ///
  /// The task only runs when the device has network connectivity.
  /// Calling this multiple times is safe — `existingWorkPolicy: keep` ensures
  /// only one periodic task is active at a time.
  static Future<void> registerPeriodicSync() async {
    await NativeWorkManager.enqueue(
      taskId: _periodicTaskId,
      trigger: const TaskTrigger.periodic(Duration(minutes: 15)),
      worker: DartWorker(callbackId: _callbackId),
      // maxRetries is deliberately NOT set here: per Constraints.maxRetries'
      // own doc comment, it applies to one-time/chained/graph tasks only —
      // "not periodic (a periodic run's attempt count only resets on
      // success, so a per-run cap would disable retries permanently)". It
      // was previously passed here as dead configuration.
      // The retry policy is written out rather than using the equivalent
      // Constraints.networkRequired constant: these values define how a
      // failed outbox sync backs off, so they should be reviewable here
      // instead of inherited invisibly from the package's defaults.
      // ignore: use_named_constants
      constraints: const Constraints(
        requiresNetwork: true,
        // ignore: avoid_redundant_argument_values
        backoffPolicy: BackoffPolicy.exponential,
        // ignore: avoid_redundant_argument_values
        backoffDelayMs: 30000, // 30s initial backoff
      ),
      existingPolicy: ExistingTaskPolicy.keep,
    );

    Log.d('BackgroundSyncScheduler: periodic sync registered (15 min interval)');
  }

  /// Enqueues a one-time immediate sync (e.g. after a batch of offline writes).
  ///
  /// Useful when the app detects it came back online and wants an immediate
  /// flush without waiting for the next periodic window.
  static Future<void> triggerImmediateSync() async {
    await NativeWorkManager.enqueue(
      taskId: 'immediate_outbox_sync_${DateTime.now().millisecondsSinceEpoch}',
      worker: DartWorker(callbackId: _callbackId),
      constraints: const Constraints(
        requiresNetwork: true,
        maxRetries: 2,
      ),
    );

    Log.d('BackgroundSyncScheduler: immediate sync enqueued');
  }

  /// Cancels the periodic sync task.
  ///
  /// Call this when the user logs out to prevent background network calls
  /// with an expired token.
  static Future<void> cancelPeriodicSync() async {
    await NativeWorkManager.cancel(taskId: _periodicTaskId);
    Log.d('BackgroundSyncScheduler: periodic sync cancelled');
  }
}
