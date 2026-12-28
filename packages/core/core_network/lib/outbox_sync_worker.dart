import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network/interceptor/offline_write_interceptor.dart';
import 'package:core_network/interceptor/outbox_purpose_guard.dart';
import 'package:core_network/interceptor/retry_interceptor.dart';
import 'package:core_network/interceptor/session_guard.dart';
import 'package:core_network/outbox_account.dart';
import 'package:core_network/outbox_notice.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_storage/database/app_database.dart';
import 'package:core_storage/database/daos/outbox_dao.dart';
import 'package:core_utils/log_util.dart';
import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:uuid/uuid.dart';

/// Worker responsible for synchronizing offline Outbox items with the backend.
///
/// Listens for network connectivity changes and attempts to process pending
/// items whenever the device comes online.
///
/// ## Concurrency safety
/// Within one isolate, a single [_syncCompleter] acts as a mutex: a second
/// [processOutbox] call while a cycle runs waits for that cycle instead of
/// starting another.
///
/// Across isolates (the app and the background task can both run a worker on
/// the same database), every row is claimed with a lease through
/// [OutboxDao.claimNext], and only the claim's owner may finish it. A worker
/// killed mid-request leaves its row `syncing` until the lease runs out; then
/// any worker may claim it again. The stable idempotency key makes that replay
/// safe if the first request did reach the server.
///
/// ## Order
/// Rows are sent strictly in the order they were created: a cycle stops at
/// the first row that has to wait (a transient failure, or a row another
/// worker holds), so a later write never overtakes an earlier one.
///
/// ## Registration
/// Lazy: it is created when the runtime first asks for it, after the
/// integrations and `AppExtensions.overrideDependencies` have replaced the
/// services it takes (the notice sink). Created during the generated
/// registrations, it kept the base's log-only sink.
@lazySingleton
class OutboxSyncWorker {
  OutboxSyncWorker(
    this._db,
    this._restClient,
    this._connectivity, {
    IOutboxNoticeSink? noticeSink,
    OutboxAccount? account,
    TokenCache? tokenCache,
    @ignoreParam Random? random,
  }) : _noticeSink = noticeSink,
       _account = account,
       _tokenCache = tokenCache,
       _random = random ?? Random() {
    _outboxDao = _db.outboxDao;
    _init();
  }

  static const int _kMaxRetries = 10;

  /// How long a claim lasts. Longer than one request can take, retries
  /// included, so a live worker never loses its row mid-request.
  static const Duration claimLease = Duration(minutes: 5);

  /// Identifies this worker's claims in the database.
  final String _owner = const Uuid().v4();

  final LocalDatabase _db;
  final IRestClient _restClient;
  final Connectivity _connectivity;
  final IOutboxNoticeSink? _noticeSink;

  /// The signed-in account. When given, only its rows are sent, and nothing
  /// is sent while no session is active: a row sent without a token got a
  /// 401 on every attempt until it was given up as dead_letter, and once the
  /// next account signed in it would have gone out with that account's token.
  final OutboxAccount? _account;
  final Random _random;
  late final OutboxDao _outboxDao;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  /// When given, a sign-in starts a cycle at once: the writes that waited
  /// for that account (ADR-019) go out without waiting for the timer.
  final TokenCache? _tokenCache;
  StreamSubscription<void>? _sessionSub;
  Timer? _retryTimer;
  Timer? _wakeTimer;
  DateTime? _wakeAt;

  /// Non-null while a sync cycle is in progress.
  /// Acts as a lightweight mutex — callers check this before starting a cycle.
  Completer<void>? _syncCompleter;

  void _init() {
    _sessionSub = _tokenCache?.sessionStarts.listen((_) async {
      Log.d('OutboxSyncWorker: a session started, sending its waiting writes...');
      // Rows that failed while nobody was signed in (a 401 as the session
      // ended) would otherwise wait out their backoff.
      try {
        await _outboxDao.retryFailedNow();
      } on Object catch (e) {
        Log.w('OutboxSyncWorker: could not reset retry times: $e');
      }
      await processOutbox();
    });
    _connectivitySub = _connectivity.onConnectivityChanged.listen((results) async {
      if (results.any((r) => r != ConnectivityResult.none)) {
        Log.d('OutboxSyncWorker: Network restored, triggering sync...');
        // Rows that failed while offline would otherwise wait out their
        // backoff (up to 10 minutes) with the network already back.
        try {
          await _outboxDao.retryFailedNow();
        } on Object catch (e) {
          Log.w('OutboxSyncWorker: could not reset retry times: $e');
        }
        await processOutbox();
      }
    });

    // Periodically retry failed items every 60 seconds if online.
    _retryTimer = Timer.periodic(const Duration(minutes: 1), (_) async {
      final results = await _connectivity.checkConnectivity();
      if (results.any((r) => r != ConnectivityResult.none)) {
        Log.d('OutboxSyncWorker: Periodic timer triggering outbox sync...');
        await processOutbox();
      }
    });
  }

  /// Triggers a synchronization cycle.
  ///
  /// If a cycle is already running, returns immediately without starting
  /// a second parallel cycle — this prevents duplicate processing of the
  /// same outbox items when connectivity events fire in rapid succession.
  Future<void> processOutbox() async {
    // Guard: skip if already processing, but wait for the running cycle to finish.
    if (_syncCompleter != null && !_syncCompleter!.isCompleted) {
      return _syncCompleter!.future;
    }

    final completer = Completer<void>();
    _syncCompleter = completer;

    try {
      var sent = 0;
      _sessionChanges = 0;
      while (true) {
        // Asked again for every row: the user can log out, and another sign
        // in, while a cycle runs. The epoch is read first, so a session that
        // ends at any point after it makes the request stale.
        final epoch = _account?.sessionEpoch;
        final account = await _account?.active();
        if (_account != null && account == null) {
          Log.d('OutboxSyncWorker: no active session; outbox held.');
          break;
        }
        final item = await _outboxDao.claimNext(
          owner: _owner,
          lease: claimLease,
          account: account,
        );
        if (item == null) break;
        final keepGoing = await _syncItem(item, epoch: epoch, account: account);
        sent++;
        if (!keepGoing) break;
      }
      if (sent > 0) Log.d('OutboxSyncWorker: processed $sent item(s).');
    } on Object catch (e, s) {
      Log.e(
        'OutboxSyncWorker: Failed to process outbox',
        error: e,
        stackTrace: s,
      );
    } finally {
      completer.complete();
      // Reset so the next connectivity event can start a fresh cycle.
      if (_syncCompleter == completer) _syncCompleter = null;
    }
  }

  /// Rows given back in this cycle because the session had changed.
  int _sessionChanges = 0;

  /// Sends one claimed row. Returns whether the cycle may go on to the next
  /// row: `false` when this row has to be retried later, so later rows wait
  /// behind it.
  Future<bool> _syncItem(OutboxItem item, {int? epoch, String? account}) async {
    final _StoredRequest request;
    try {
      request = _StoredRequest.decode(item);
    } on Object catch (e) {
      // A row that cannot be decoded will never decode. Retrying it forever
      // would also block every row behind it, so it is parked for the user.
      Log.e('OutboxSyncWorker: item ${item.id} cannot be decoded', error: e);
      await _park(item, 'rejected', 'Invalid stored request: ${e.runtimeType}');
      return true;
    }

    // Its purpose can be turned off while it is being sent: the row is gone
    // then, and the request is stopped. It ends like any failed one below,
    // except that there is no row left to retry.
    final purpose = item.purpose;
    final stop = purpose == null ? null : CancelToken();
    final removed = stop == null
        ? null
        : _outboxDao
              .claimLost(item.id, _owner)
              .listen((_) => stop.cancel(), onError: (Object _) {});
    try {
      await _restClient.getDio().request<dynamic>(
        item.path,
        data: request.data,
        cancelToken: stop,
        queryParameters: request.queryParameters,
        options: Options(
          method: item.method,
          headers: request.headers,
          extra: {
            'x-trace-id': item.traceId,
            SessionGuard.epochExtra: ?epoch,
            SessionGuard.accountExtra: ?account,
            OfflineWriteInterceptor.purposeExtra: ?purpose,
            if (purpose != null) OutboxPurposeGuard.claimExtra: (id: item.id, owner: _owner),
            'isIdempotent': true, // Allow RetryInterceptor to safely retry POST/PATCH outbox items
            // Propagate the stable idempotency key from the outbox record so
            // IdempotencyInterceptor reuses it across retries instead of
            // generating a new UUID each time.
            if (item.idempotencyKey != null)
              'idempotency_key': item.idempotencyKey,
          },
        ),
      );

      if (!await _outboxDao.completeClaim(item.id, _owner)) {
        Log.w('OutboxSyncWorker: claim on item ${item.id} was lost before it finished');
      } else {
        await _announce(item);
      }
      Log.d(
        'OutboxSyncWorker: Successfully synced item ${item.id} (${item.path})',
      );
      return true;
    } on DioException catch (e) {
      // The session ended before the row was accepted. It waits, with no
      // retry spent, until its account signs in again.
      if (e.error is SessionChangedException || (_account?.isFromEndedSession(e) ?? false)) {
        await _release(item, 'pending');
        // Go on for the user who is signed in now, but never in circles.
        return ++_sessionChanges < 3;
      }
      // Network / 5xx and a few "try again" 4xx are transient. Any other 4xx is
      // the server permanently refusing the request. That must NOT be deleted
      // silently — for a payment the user would never learn it did not happen —
      // so it is parked as `rejected`, with the reason, for the UI / support.
      final statusCode = e.response?.statusCode;
      // This release is no longer supported: nothing can go out until the
      // app is updated. The row stays as it is (no retry spent), and so do
      // the rows behind it; the updated app sends them.
      if (statusCode == HttpStatus.upgradeRequired) {
        Log.w('OutboxSyncWorker: the API requires an app update; item ${item.id} kept for it');
        await _release(item, 'pending', lastError: _describe(e));
        return false;
      }
      if (statusCode != null &&
          statusCode < 500 &&
          statusCode >= 400 &&
          !_isTransientClientError(statusCode)) {
        Log.w(
          'OutboxSyncWorker: Permanent failure for item ${item.id} '
          '(HTTP $statusCode). Marking rejected.',
        );
        await _park(item, 'rejected', _describe(e));
        return true;
      }
      return _retryLater(
        item,
        _describe(e),
        notBefore: RetryInterceptor.retryAfter(e.response, DateTime.now()),
      );
    } on Object catch (e) {
      Log.e(
        'OutboxSyncWorker: Unexpected error syncing item ${item.id}',
        error: e,
      );
      // Counted and backed off like any transient failure, so an error that
      // keeps happening ends in dead_letter instead of looping forever.
      return _retryLater(item, 'Unexpected error: ${e.runtimeType}');
    } finally {
      await removed?.cancel();
    }
  }

  /// Shows the row's notice, if it has one. Only the worker that completed
  /// the claim gets here, so a notice is shown once.
  Future<void> _announce(OutboxItem item) async {
    final sink = _noticeSink;
    final notice = OutboxNotice.tryDecode(item.notice);
    if (sink == null || notice == null) return;
    try {
      await sink.show(notice);
    } on Object catch (e) {
      Log.w('OutboxSyncWorker: notice of item ${item.id} not shown: $e');
    }
  }

  /// Schedules [item] for a later attempt, or moves it to `dead_letter` once
  /// the retry budget is spent. Returns whether later rows may still be sent.
  ///
  /// [notBefore] is the wait a server asked for (`Retry-After`); the row is
  /// not tried again sooner than that.
  Future<bool> _retryLater(
    OutboxItem item,
    String reason, {
    Duration? notBefore,
  }) async {
    final nextRetryCount = item.retryCount + 1;
    if (nextRetryCount > _kMaxRetries) {
      Log.w(
        'OutboxSyncWorker: Max retries exceeded for item ${item.id} (${item.path}). Moving to dead_letter.',
      );
      await _park(item, 'dead_letter', reason);
      return true;
    }

    // Exponential backoff with Full Jitter to prevent Thundering Herd.
    final backoffLimit = min(
      30 * pow(2, item.retryCount).toInt(),
      600, // 10-minute cap
    );
    // Full Jitter generates a random delay between 0 and backoffLimit
    final jitterSeconds = _random.nextInt(backoffLimit + 1);
    var wait = Duration(seconds: jitterSeconds);
    if (notBefore != null && notBefore > wait) wait = notBefore;
    final nextRetryAt = DateTime.now().add(wait);

    final released = await _release(
      item,
      'failed',
      retryCount: nextRetryCount,
      nextRetry: nextRetryAt,
      lastError: reason,
    );
    // Removed, or taken over by another worker: it does not hold up the rest.
    if (!released) return true;
    _wakeUpAt(wait);
    Log.w(
      'OutboxSyncWorker: Transient failure for item ${item.id}. '
      'Retrying at $nextRetryAt (backoffLimit=${backoffLimit}s, '
      'jitterDelay=${jitterSeconds}s, '
      'attempt=$nextRetryCount).',
    );
    return false;
  }

  /// The periodic timer only looks every minute. A row due sooner than that
  /// (most first retries are a few seconds out) gets a one-off cycle when it
  /// is due, so an online user does not wait up to a minute for a write
  /// that failed once.
  void _wakeUpAt(Duration wait) {
    if (wait >= const Duration(minutes: 1)) return;
    final at = DateTime.now().add(wait);
    final current = _wakeAt;
    if (current != null && current.isBefore(at) && _wakeTimer?.isActive == true) {
      return;
    }
    _wakeTimer?.cancel();
    _wakeAt = at;
    _wakeTimer = Timer(wait + const Duration(milliseconds: 200), () async {
      _wakeAt = null;
      final results = await _connectivity.checkConnectivity();
      if (results.any((r) => r != ConnectivityResult.none)) {
        await processOutbox();
      }
    });
  }

  /// Ends [item] for good (`rejected` / `dead_letter`) and cancels the later
  /// rows of its dependency group, which must not be sent without it (the
  /// payment of an order the server refused).
  Future<void> _park(OutboxItem item, String status, String reason) async {
    await _release(item, status, lastError: reason);
    final group = item.groupKey;
    if (group == null) return;
    final cancelled = await _outboxDao.cancelGroupAfter(
      afterId: item.id,
      groupKey: group,
      account: item.accountId,
      reason: 'Cancelled: an earlier request of group $group was $status ($reason)',
    );
    if (cancelled > 0) {
      Log.w('OutboxSyncWorker: cancelled $cancelled row(s) of group $group '
          'after item ${item.id} was $status');
    }
  }

  /// Whether this worker still held the row.
  Future<bool> _release(
    OutboxItem item,
    String status, {
    int? retryCount,
    DateTime? nextRetry,
    String? lastError,
  }) async {
    final released = await _outboxDao.releaseClaim(
      item.id,
      _owner,
      status: status,
      retryCount: retryCount,
      nextRetry: nextRetry,
      lastError: lastError,
    );
    if (!released) {
      Log.w('OutboxSyncWorker: claim on item ${item.id} was lost; '
          'leaving it to the worker that holds it now');
    }
    return released;
  }

  /// 4xx codes that mean "not now" rather than "no":
  /// 401 (session must be refreshed/re-established), 408 timeout, 409 (an
  /// idempotent request with this key is still being processed), 425 too early,
  /// 429 rate limited.
  static bool _isTransientClientError(int status) =>
      status == 401 ||
      status == 408 ||
      status == 409 ||
      status == 425 ||
      status == 429;

  /// One line, no request/response bodies: `HTTP 422 wall.001 Insufficient funds`.
  static String _describe(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    var detail = '';
    if (data is Map && data['error'] is Map) {
      final err = data['error'] as Map;
      detail = '${err['code'] ?? ''} ${err['message'] ?? ''}'.trim();
    }
    final base = status != null ? 'HTTP $status' : e.type.name;
    final text = detail.isEmpty ? base : '$base $detail';
    return text.length > 300 ? text.substring(0, 300) : text;
  }

  @disposeMethod
  void dispose() {
    _connectivitySub?.cancel();
    _sessionSub?.cancel();
    _retryTimer?.cancel();
    _wakeTimer?.cancel();
  }
}

/// The parts of a queued request that are stored as JSON.
class _StoredRequest {
  const _StoredRequest(this.data, this.queryParameters, this.headers);

  factory _StoredRequest.decode(OutboxItem item) {
    final data = item.payload != null ? jsonDecode(item.payload!) : null;
    final query = item.queryParameters != null
        ? Map<String, dynamic>.from(jsonDecode(item.queryParameters!) as Map)
        : null;
    final headers = item.headers != null
        ? Map<String, dynamic>.from(jsonDecode(item.headers!) as Map)
        : null;
    return _StoredRequest(data, query, headers);
  }

  final Object? data;
  final Map<String, dynamic>? queryParameters;
  final Map<String, dynamic>? headers;
}
