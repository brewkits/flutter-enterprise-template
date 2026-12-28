import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_network/interceptor/outbox_purpose_guard.dart';
import 'package:core_network/outbox_account.dart';
import 'package:core_network/outbox_notice.dart';
import 'package:core_storage/database/app_database.dart';
import 'package:core_storage/database/daos/outbox_dao.dart';
import 'package:core_utils/log_util.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:uuid/uuid.dart';

/// Interceptor that automatically intercepts failed state-changing requests (POST, PUT, DELETE, PATCH)
/// marked with `extra['offline_write'] = true` and queues them to the Drift database outbox table.
///
/// It intercepts both proactively when the device is completely offline and reactively when
/// requests fail due to transient network issues (timeouts, socket errors, or 502/503 status codes).
class OfflineWriteInterceptor extends Interceptor {
  OfflineWriteInterceptor({
    required OutboxDao outboxDao,
    Connectivity? connectivity,
    OutboxAccount? account,
  })  : _outboxDao = outboxDao,
        _connectivity = connectivity ?? Connectivity(),
        _account = account;

  final OutboxDao _outboxDao;
  final Connectivity _connectivity;

  /// Stamps each queued row with the signed-in account, so it is only ever
  /// sent for that account. With an account given, a write made while no
  /// session is active is not queued (it fails like any offline request):
  /// it has no account to be sent for.
  final OutboxAccount? _account;

  Future<String?> _currentAccount() async {
    final account = _account;
    if (account == null) return null;
    final active = await account.active();
    if (active == null) throw const _NoActiveSession();
    return active;
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (_isWriteRequest(options) && options.extra['offline_write'] == true) {
      final connectivityResult = await _connectivity.checkConnectivity();
      final isOffline = connectivityResult.contains(ConnectivityResult.none) ||
          connectivityResult.isEmpty;
      // A request of a group with rows still queued must wait behind them:
      // sent now, the payment could reach the server before its order.
      final group = options.extra[groupExtra];
      final String? account;
      try {
        account = await _currentAccount();
        options.extra[_accountKey] = account;
      } on _NoActiveSession {
        // The rest of a unit of work whose first request found the session
        // over: its order waits for that user, so its payment does too.
        final owner = group is String ? await _outboxDao.accountOfOpenGroup(group) : null;
        options.extra[_accountKey] = owner;
        final kept = owner == null ? null : await keep(options);
        if (kept != null) return handler.resolve(kept);
        Log.w('OfflineWriteInterceptor: no active session; ${options.path} is not queued');
        return handler.next(options);
      }
      final behindGroup = !isOffline &&
          group is String &&
          await _outboxDao.hasOpenInGroup(group, account: account);
      // A request that must follow everything queued before it (e.g. closing
      // a shift after its orders) always goes through the outbox.
      final always = options.extra[alwaysQueueExtra] == true;

      if (isOffline || behindGroup || always) {
        Log.d('OfflineWriteInterceptor: Device is offline. Queuing request ${options.path} preemptively...');
        final OutboxItemsCompanion item;
        try {
          item = await _queueRequest(options, account);
        } on OutboxPurposeOffException catch (e) {
          // Ended here, never passed on: the device may well be online.
          return handler.reject(OutboxPurposeGuard.error(options, e.purpose), true);
        } on Object catch (e) {
          // Not storable (e.g. a multipart upload). Let it fail as offline
          // rather than crash the request pipeline.
          Log.e('OfflineWriteInterceptor: Failed to queue request', error: e);
          return handler.next(options);
        }
        return handler.resolve(
          queuedResponse(
            options,
            item,
            always
                ? 'Queued Behind Outbox'
                : behindGroup
                    ? 'Queued Behind Group'
                    : 'Queued Offline (Preemptive)',
          ),
        );
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    if (_isWriteRequest(options) && options.extra['offline_write'] == true) {
      final isNetworkError =
          err.type == DioExceptionType.connectionError ||
          err.type == DioExceptionType.connectionTimeout ||
          err.type == DioExceptionType.receiveTimeout ||
          err.type == DioExceptionType.sendTimeout ||
          (err.type == DioExceptionType.unknown && err.error is SocketException);

      final statusCode = err.response?.statusCode;
      final isTransientServerError = statusCode == HttpStatus.badGateway ||
          statusCode == HttpStatus.serviceUnavailable;
      // The API stopped supporting this release: the write is kept for the
      // updated app to send, never refused for good.
      final isUpgradeRequired = statusCode == HttpStatus.upgradeRequired;

      // Its user logged out before it was accepted: it waits for that user
      // like any other queued write.
      final sessionEnded = _account?.isFromEndedSession(err) ?? false;

      if (isNetworkError || isTransientServerError || isUpgradeRequired || sessionEnded) {
        Log.d('OfflineWriteInterceptor: Transient network failure. Queuing request ${options.path}...');
        final kept = await keep(options);
        if (kept != null) return handler.resolve(kept);
      }
    }
    handler.next(err);
  }

  /// Queues a write that was not carried out, for the account that made it.
  /// Null when it did not opt in or cannot be stored: then it has failed.
  Future<Response<dynamic>?> keep(RequestOptions options) async {
    if (!_isWriteRequest(options) || options.extra['offline_write'] != true) return null;
    try {
      final item = await _queueRequest(options, await _accountOf(options));
      return queuedResponse(options, item, 'Queued Offline (Fallback)');
    } on OutboxPurposeOffException catch (e) {
      Log.d('OfflineWriteInterceptor: ${options.path} is not queued: $e');
      return null;
    } on Object catch (e) {
      Log.e('OfflineWriteInterceptor: Failed to queue request', error: e);
      return null;
    }
  }

  static const _accountKey = 'outbox_account_at_request';

  /// Who made the request. Not who is signed in now: a write that fails after
  /// its user logged out would be queued for the next one.
  Future<String?> _accountOf(RequestOptions options) async {
    if (!options.extra.containsKey(_accountKey)) return _currentAccount();
    final account = options.extra[_accountKey] as String?;
    if (account == null && _account != null) throw const _NoActiveSession();
    return account;
  }

  bool _isWriteRequest(RequestOptions options) {
    final method = options.method.toUpperCase();
    return method == 'POST' ||
        method == 'PUT' ||
        method == 'DELETE' ||
        method == 'PATCH';
  }

  /// Response key that marks a request as queued in the outbox, not sent.
  /// BaseRemoteDataSource turns such a response into a
  /// `QueuedOfflineException`, so callers get a typed outcome instead of a
  /// body that does not match the model they expect.
  static const queuedOfflineExtra = 'queued_offline';

  /// Request extra naming the request's dependency group (see
  /// `OutboxItems.groupKey`). Use one group per unit of work whose requests
  /// must be delivered in order or not at all, e.g. `order-<id>` for an order
  /// and its payment.
  static const groupExtra = 'outbox_group';

  /// Request extra naming what the request is for, e.g. `habit-tracking` (see
  /// `OutboxItems.purpose`). A user can turn a purpose off with
  /// `OutboxPurposes`: its queued requests are deleted, and later ones, queued
  /// or not, are refused.
  static const purposeExtra = 'outbox_purpose';

  /// Request extra holding an [OutboxNotice] to show when the queued request
  /// is delivered (see `OutboxItems.notice`).
  static const noticeExtra = 'outbox_notice';

  /// Request extra: `true` queues the request in the outbox even online, so
  /// it is delivered after every row queued before it (the outbox sends in
  /// order). Start a delivery cycle afterwards; nothing is sent until one
  /// runs.
  static const alwaysQueueExtra = 'outbox_always';

  /// The 202 response returned for a queued request. The body is kept for
  /// callers that use Dio directly.
  @visibleForTesting
  static Response<dynamic> queuedResponse(
    RequestOptions options,
    OutboxItemsCompanion item,
    String statusMessage,
  ) {
    return Response<dynamic>(
      requestOptions: options,
      data: {
        'status': 'queued_offline',
        'idempotency_key': item.idempotencyKey.value,
      },
      statusCode: HttpStatus.accepted, // 202
      statusMessage: statusMessage,
      extra: {
        queuedOfflineExtra: true,
        'idempotency_key': item.idempotencyKey.value,
      },
    );
  }

  /// Headers that interceptors add again when the request is replayed, or
  /// that must never be written to disk. Compared in lower case.
  static const _headersNotStored = {
    'authorization',
    'proxy-authorization',
    'cookie',
    'content-length',
    'host',
    'x-api-key',
    'x-signature',
    'x-timestamp',
    'x-device-id',
    'x-idempotency-key',
    'x-trace-id',
    'x-client-type',
    'x-device-name',
    'x-platform',
    'x-app-version',
    'x-os-version',
    'x-language',
  };

  Future<OutboxItemsCompanion> _queueRequest(
    RequestOptions options,
    String? account,
  ) async {
    final payload = options.data != null ? jsonEncode(options.data) : null;
    final idempotencyKey = (options.headers['X-Idempotency-Key'] as String?) ??
        (options.extra['idempotency_key'] as String?) ??
        const Uuid().v4();
    final traceId = (options.headers['X-Trace-ID'] as String?) ??
        (options.extra['x-trace-id'] as String?) ??
        const Uuid().v4();

    final query = options.queryParameters;
    final headers = <String, dynamic>{
      for (final entry in options.headers.entries)
        if (!_headersNotStored.contains(entry.key.toLowerCase()) && entry.value != null)
          entry.key: entry.value is String || entry.value is num || entry.value is bool
              ? entry.value
              : entry.value.toString(),
    };

    final item = OutboxItemsCompanion(
      path: Value(options.path),
      method: Value(options.method),
      payload: Value(payload),
      queryParameters: Value(query.isEmpty ? null : jsonEncode(query, toEncodable: _encodeQueryValue)),
      headers: Value(headers.isEmpty ? null : jsonEncode(headers)),
      status: const Value('pending'),
      idempotencyKey: Value(idempotencyKey),
      traceId: Value(traceId),
      groupKey: Value(options.extra[groupExtra] as String?),
      purpose: Value(options.extra[purposeExtra] as String?),
      accountId: Value(account),
      notice: Value(switch (options.extra[noticeExtra]) {
        final OutboxNotice n => n.encode(),
        _ => null,
      }),
    );

    await _outboxDao.insertItem(item);
    return item;
  }

  /// Query values that are not JSON (a DateTime, an enum) are sent as their
  /// string form, which is also what Dio puts in the URL.
  static Object? _encodeQueryValue(Object? value) => value.toString();
}

/// No session is signed in, so a write cannot be queued for anyone.
class _NoActiveSession implements Exception {
  const _NoActiveSession();
}
