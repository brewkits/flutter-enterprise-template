import 'dart:async';
import 'dart:io';

import 'package:core_domain/domain/session_signing_key.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_error/unauthorized_exception.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network/api_constants.dart';
import 'package:core_network/interceptor/api_host.dart';
import 'package:core_network/interceptor/base_interceptor.dart';
import 'package:core_network/interceptor/hmac_interceptor.dart';
import 'package:core_network/interceptor/replayable_body.dart';
import 'package:core_network/interceptor/session_guard.dart';
import 'package:core_network/rest_client.dart';
import 'package:core_network/token_refresh_lease.dart';
import 'package:core_network_api/i_token_refresher.dart';
import 'package:core_storage/database/daos/api_cache_dao.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:core_utils/jwt_utils.dart';
import 'package:core_utils/log_util.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Intercepts 401 Unauthorized responses and attempts a token refresh.
///
/// **Concurrency safety:** A single [Completer] acts as a gate — only the
/// first failing request triggers a refresh. Every subsequent 401 that arrives
/// while a refresh is in-flight waits on the same [Completer] instead of
/// issuing a second refresh call. This prevents the "double-refresh" race
/// condition where two concurrent requests both detect 401 and both try to
/// refresh the token simultaneously (causing the server to invalidate both).
class RefreshTokenInterceptor extends BaseInterceptor {
  RefreshTokenInterceptor({
    required LocalStorage localStorage,
    required RestClient restClient,
    required ITokenRefresher refresher,
    required TokenCache tokenCache,
    required SessionRepository sessionRepository,
    ApiCacheDao? apiCacheDao,
    TokenRefreshLease? lease,
    this.keepWrite,
    this.refreshTimeout = const Duration(seconds: 15),
    this.maxRefreshDuration = const Duration(seconds: 90),
  }) : _localStorage = localStorage,
       _restClient = restClient,
       _refresher = refresher,
       _tokenCache = tokenCache,
       _sessionRepository = sessionRepository,
       _apiCacheDao = apiCacheDao,
       _lease = lease;
  final LocalStorage _localStorage;
  final RestClient _restClient;
  final ITokenRefresher _refresher;
  final TokenCache _tokenCache;
  final SessionRepository _sessionRepository;

  /// Cleared when the server ends the session, so the next account to sign in
  /// on this device is never served the previous account's cached responses
  /// (cache keys are not per user).
  final ApiCacheDao? _apiCacheDao;

  /// Keeps another isolate from using the same refresh token meanwhile.
  final TokenRefreshLease? _lease;

  /// `OfflineWriteInterceptor.keep`. This interceptor is the last of the
  /// chain, so a request it refuses is seen by no other: without this, the
  /// write that found out the session was over was lost.
  final Future<Response<dynamic>?> Function(RequestOptions options)? keepWrite;

  /// How long requests wait for a refresh before they fail as a temporary
  /// failure (the session is kept). The refresh itself goes on, up to
  /// [maxRefreshDuration]: the server may already have replaced the refresh
  /// token, and dropping its answer would leave the app with a used one,
  /// which signs the user out at the next refresh.
  final Duration refreshTimeout;
  final Duration maxRefreshDuration;

  /// The refresh that is running, with the session it is for.
  ({int epoch, Future<String> token})? _running;

  Completer<String>? _refreshCompleter;

  final List<MapEntry<DioException, ErrorInterceptorHandler>> _pendingRequests =
      [];

  /// Refreshes an access token that is about to expire *before* the request
  /// is built. Add it to the chain ahead of HeaderInterceptor and
  /// HmacInterceptor (RestClient does), so the request goes out with the new
  /// token **and** is signed with the session key the refresh issued.
  ///
  /// This used to run in this interceptor's own `onRequest`, which sits at
  /// the end of the chain: the request had already been signed with the old
  /// key and `X-Key-Id`, and only its Authorization header was swapped. A
  /// backend that retires the old key on refresh rejected it.
  late final Interceptor proactiveRefresh = InterceptorsWrapper(
    onRequest: _refreshBeforeSending,
  );

  Future<void> _refreshBeforeSending(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final shouldIgnore = ApiConstants.pathsToIgnoreCheckRefreshToken.any(
      (p) => options.path.contains(p),
    );

    if (!shouldIgnore && isApiHostRequest(options)) {
      // Once the session has ended, storage may still hold its token until
      // logout finishes clearing it: it must not start a refresh.
      final token =
          _tokenCache.accessToken ??
          (_tokenCache.isSessionEnded
              ? null
              : await _localStorage.read<String>(StorageKey.userAccessToken));

      if (token != null && JwtUtils.isTokenExpiring(token, now: HmacInterceptor.serverNow())) {
        Log.d('Proactive token refresh triggered.');
        if (_refreshCompleter == null) {
          _refreshCompleter = Completer<String>();
          unawaited(_performRefresh());
        }

        try {
          await _refreshCompleter!.future.timeout(const Duration(seconds: 30));
          // HeaderInterceptor and HmacInterceptor, further down, now read
          // the new token and key from TokenCache. A 401 for a token issued
          // a moment ago is not answered with yet another refresh.
          options.extra['_token_refreshed'] = true;
        } on Object catch (_) {
          // If proactive refresh fails, allow the request to proceed with
          // the token it has. It will fail with 401 and go through the
          // regular `onError` flow.
        }
      }
    }

    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final shouldIgnore = ApiConstants.pathsToIgnoreCheckRefreshToken.any(
      (p) => err.requestOptions.path.contains(p),
    );

    // The user of this request logged out. Its 401 says nothing about the
    // session of whoever is signed in now, and must not be retried with
    // their token or end their session.
    if (isApiHostRequest(err.requestOptions) &&
        !_tokenCache.isSessionEnded &&
        SessionGuard.isStale(err.requestOptions, _tokenCache)) {
      handler.reject(SessionGuard.error(err.requestOptions));
      return;
    }

    // If this request was already retried after a successful token refresh and
    // it still gets a 401, the new token is also invalid (revoked server-side,
    // clock skew, etc.). Starting another refresh cycle here would loop forever:
    //   request → 401 → refresh → retry → 401 → refresh → retry → ...
    // Break the cycle by passing the error straight through.
    final alreadyRetried = err.requestOptions.extra['_token_refreshed'] == true;

    if (err.response?.statusCode != HttpStatus.unauthorized ||
        shouldIgnore ||
        alreadyRetried ||
        // A 401 from another host says nothing about our session.
        !isApiHostRequest(err.requestOptions)) {
      handler.next(err);
      return;
    }

    // A guest's request: it carried no token and there is no session to
    // refresh or end. The caller gets the plain 401 (`ApiCode.unauthorized`)
    // and can ask the user to sign in.
    if (await _isGuestRequest(err.requestOptions)) {
      handler.next(err);
      return;
    }

    // A 401 for a request sent before logout: the session is already over,
    // and refreshing now would read its refresh token (if storage is not
    // cleared yet) and sign the previous account back in.
    if (_tokenCache.isSessionEnded) {
      handler.reject(_createUnauthorizedException(err));
      return;
    }

    // Sent with a token that has since been replaced (another request's
    // refresh finished while this one was in flight): send it again with
    // the current token instead of refreshing a second time.
    final sentWith = err.requestOptions.headers['Authorization'];
    final current = _tokenCache.accessToken;
    if (_refreshCompleter == null &&
        current != null &&
        sentWith is String &&
        sentWith != 'Bearer $current') {
      await _retry(MapEntry(err, handler), current);
      return;
    }

    _pendingRequests.add(MapEntry(err, handler));

    if (_refreshCompleter != null) {
      // A refresh is already in-flight. Wait for it to complete rather than
      // issuing a parallel refresh (which would revoke the in-flight token).
      // Do NOT call _retryPendingRequests or _rejectAllPending here —
      // the owner drains _pendingRequests once the refresh settles.
      try {
        await _refreshCompleter!.future.timeout(const Duration(seconds: 30));
      } on Object catch (error) {
        // The owner may have already called _rejectAllPending() (which removes
        // this entry and rejects its handler). If so, this is a no-op.
        // If the owner did NOT handle it (e.g. a future refactor changes the
        // error path), we reject proactively to guarantee the UI gets an error
        // rather than spinning forever.
        //
        // We remove the entry first so _rejectAllPending() won't try to reject
        // an already-rejected handler (double-reject crashes Dio).
        final wasStillPending = _pendingRequests.remove(
          _pendingRequests
              .where((e) => identical(e.value, handler))
              .firstOrNull,
        );
        if (wasStillPending) {
          // Only the refresh owner decides that the session is over; a
          // waiter that gives up on its own reports a temporary failure.
          await _refuse(handler, _createRefreshUnavailableException(err, error));
        }
      }
      return;
    }

    _refreshCompleter = Completer<String>();
    unawaited(_performRefresh());
  }

  /// Refreshes for the requests waiting in [_pendingRequests] and answers
  /// them.
  Future<void> _performRefresh() async {
    final String newAccessToken;
    try {
      newAccessToken = await _refresh().timeout(refreshTimeout);
    } on Object catch (e, stack) {
      final sessionOver = e is _SessionEndedDuringRefresh || isSessionRejected(e);
      if (kDebugMode) {
        Log.e(
          sessionOver
              ? 'Token refresh: the session has ended'
              : 'Token refresh failed temporarily; keeping the session',
          error: e,
          stackTrace: stack,
        );
      }
      // Reset before completing, so a new 401 starts a new wait.
      final completer = _refreshCompleter!;
      _refreshCompleter = null;
      completer
        ..completeError(e)
        // No concurrent request may be waiting for it.
        ..future.ignore();
      // No connection, timeout, 5xx...: the refresh token may still be valid,
      // so the stored tokens are kept and the waiting requests fail as
      // connection errors; the next request after recovery refreshes again.
      _rejectAllPending(
        (err) => sessionOver ? _createSessionOverException(err, e) : _createRefreshUnavailableException(err, e),
      );
      return;
    }

    // IMPORTANT: Reset _refreshCompleter to null BEFORE completing it and
    // before retrying pending requests. Any new 401 that arrives during the
    // retry phase will see _refreshCompleter == null and start a fresh refresh
    // cycle instead of waiting on an already-completed completer and then
    // returning with an unresolved handler (the "ghost request" race condition).
    final completer = _refreshCompleter!;
    _refreshCompleter = null;

    completer.complete(newAccessToken);
    await _retryPendingRequests(newAccessToken);
  }

  Future<bool> _isGuestRequest(RequestOptions options) async {
    if (options.headers.containsKey('Authorization') || _tokenCache.accessToken != null) return false;
    // Made since the last session ended; a request of that session, or one
    // that cannot be told apart from it, keeps the session's outcome.
    if (_tokenCache.isSessionEnded) {
      return options.extra.containsKey(SessionGuard.epochExtra) && !SessionGuard.isStale(options, _tokenCache);
    }
    final stored = await _readStored();
    return stored != null && stored.refreshToken == null && stored.account == null;
  }

  /// The new access token, from the refresh already running for this session
  /// or a new one.
  Future<String> _refresh() {
    final epoch = _tokenCache.sessionEpoch;
    final running = _running;
    if (running != null && running.epoch == epoch) return running.token;
    final started = (epoch: epoch, token: _refreshAndStore(epoch));
    _running = started;
    return started.token.whenComplete(() {
      if (identical(_running?.token, started.token)) _running = null;
    });
  }

  /// Refreshes the token of session [epoch] and stores the result. Completes
  /// whether or not anyone still waits for it.
  Future<String> _refreshAndStore(int epoch) async {
    final cached = _tokenCache.accessToken;
    final release = await _lease?.acquire();
    try {
      if (_tokenCache.sessionEpoch != epoch) throw const _SessionEndedDuringRefresh();
      final before = await _readStored();

      // Another isolate refreshed while this one waited for the lease: its
      // refresh token is used up, and its access token is the one to use.
      final storedToken = before?.accessToken;
      if (cached != null &&
          storedToken != null &&
          storedToken.isNotEmpty &&
          storedToken != cached &&
          !JwtUtils.isTokenExpiring(storedToken, now: HmacInterceptor.serverNow())) {
        return await _adoptStored(epoch, storedToken);
      }

      TokenPair? tokens;
      Object? rejection;
      StackTrace? rejectionStack;
      try {
        tokens = await _refresher.refresh().timeout(maxRefreshDuration);
        if (tokens.accessToken.isEmpty) throw UnauthorizedException();
      } on Object catch (e, stack) {
        if (!isSessionRejected(e)) rethrow;
        rejection = e;
        rejectionStack = stack;
      }

      // A logout during the call wins: the result is dropped.
      if (_tokenCache.sessionEpoch != epoch) throw const _SessionEndedDuringRefresh();
      // The same, for a session another isolate changed or ended.
      final after = await _readStored();
      if (_tokenCache.sessionEpoch != epoch) throw const _SessionEndedDuringRefresh();
      if (before != null && after != null && after.refreshToken != before.refreshToken) {
        final token = after.accessToken;
        if (after.refreshToken != null && after.account == before.account && token != null && token.isNotEmpty) {
          return await _adoptStored(epoch, token);
        }
        // Storage now belongs to another session: only this isolate's copy
        // of the old one is dropped.
        _tokenCache.invalidate();
        throw const _SessionEndedDuringRefresh();
      }

      if (rejection != null) {
        await _endSession();
        Error.throwWithStackTrace(rejection, rejectionStack!);
      }
      return await _store(epoch, tokens!);
    } finally {
      await release?.call();
    }
  }

  Future<String> _store(int epoch, TokenPair tokens) async {
    await _localStorage.write(StorageKey.userAccessToken, tokens.accessToken);
    final newRefreshToken = tokens.refreshToken;
    if (newRefreshToken != null && newRefreshToken.isNotEmpty) {
      await _localStorage.write(StorageKey.userRefreshToken, newRefreshToken);
    }
    final newSigningKey = tokens.signingKey;
    if (newSigningKey != null) {
      await _localStorage.write(
        StorageKey.sessionSigningKey,
        newSigningKey.encode(),
      );
    }
    // Logout may have run during the storage writes above. Its cleanup may be
    // over, so what was written after it is removed here, unless the next
    // user has already signed in.
    if (_tokenCache.sessionEpoch != epoch) {
      if (_tokenCache.isSessionEnded) await _localStorage.clearSession();
      throw const _SessionEndedDuringRefresh();
    }
    if (newSigningKey != null) _tokenCache.setSigningKey(newSigningKey);
    _tokenCache.set(tokens.accessToken);
    return tokens.accessToken;
  }

  /// Takes over the tokens another isolate stored.
  Future<String> _adoptStored(int epoch, String accessToken) async {
    final key = SessionSigningKey.decode(
      await _localStorage.read<String>(StorageKey.sessionSigningKey),
    );
    if (_tokenCache.sessionEpoch != epoch) throw const _SessionEndedDuringRefresh();
    _tokenCache
      ..setSigningKey(key)
      ..set(accessToken);
    return accessToken;
  }

  /// The stored session, or null when storage cannot be read right now.
  Future<({String? accessToken, String? refreshToken, String? account})?> _readStored() async {
    try {
      return (
        accessToken: await _localStorage.read<String>(StorageKey.userAccessToken),
        refreshToken: await _localStorage.read<String>(StorageKey.userRefreshToken),
        account: await _localStorage.read<String>(StorageKey.outboxAccount),
      );
    } on Object catch (e) {
      Log.w('RefreshTokenInterceptor: stored session unreadable: $e');
      return null;
    }
  }

  /// The server no longer accepts the refresh token. Drops the in-memory
  /// token first so nothing else goes out with it, then wipes storage before
  /// announcing the end of the session.
  Future<void> _endSession() async {
    _tokenCache.invalidate();
    try {
      await _localStorage.clearSession();
    } on Object catch (e) {
      Log.e('RefreshTokenInterceptor: could not clear the session', error: e);
    }
    // On its own: cache keys are not per user, so a failure above must not
    // leave this user's data for the next one.
    try {
      await _apiCacheDao?.clearAll();
    } on Object catch (e) {
      Log.e('RefreshTokenInterceptor: could not clear the API cache', error: e);
    }
    _sessionRepository.invalidate();
  }

  /// True when [error] means the refresh token itself is no longer valid, so
  /// the session must end: the refresher found nothing usable
  /// ([UnauthorizedException]) or the server answered 400, 401 or 403.
  /// Everything else (no connection, timeouts, 5xx) is temporary.
  @visibleForTesting
  static bool isSessionRejected(Object error) {
    if (error is UnauthorizedException) return true;
    if (error is DioException) {
      if (error.error is UnauthorizedException) return true;
      final status = error.response?.statusCode;
      return status == HttpStatus.badRequest ||
          status == HttpStatus.unauthorized ||
          status == HttpStatus.forbidden;
    }
    return false;
  }

  /// Retries every request that was queued during the refresh window, all at
  /// once rather than one after another, so a screen that fired several calls
  /// does not wait for each in turn.
  Future<void> _retryPendingRequests(String newAccessToken) async {
    final toRetry = List.of(_pendingRequests);
    _pendingRequests.clear();

    await Future.wait(toRetry.map((entry) => _retry(entry, newAccessToken)));
  }

  /// Sends a request that got a 401 again with [accessToken].
  Future<void> _retry(
    MapEntry<DioException, ErrorInterceptorHandler> entry,
    String accessToken,
  ) async {
    final options = entry.key.requestOptions
      ..headers['Authorization'] = 'Bearer $accessToken'
      // Mark the request so if it gets another 401 the interceptor does
      // NOT start a second refresh cycle — it passes the error through.
      ..extra['_token_refreshed'] = true;
    try {
      makeBodyReplayable(options);
      final isUpload = options.extra['is_upload'] == true;
      final customUrl = options.extra['custom_url'] as String?;
      final client = _restClient.getDio(
        customUrl: customUrl,
        isUpload: isUpload,
      );
      final retryResponse = await client.fetch<dynamic>(options);
      entry.value.resolve(retryResponse);
    } on DioException catch (e) {
      entry.value.reject(e);
    } on Object catch (e, stack) {
      // Whatever it is, the caller gets an answer.
      entry.value.reject(
        DioException(requestOptions: options, error: e, stackTrace: stack),
      );
    }
  }

  /// Rejects every pending request with the error [buildError] makes for it.
  void _rejectAllPending(DioException Function(DioException err) buildError) {
    final toReject = List.of(_pendingRequests);
    _pendingRequests.clear();
    for (final entry in toReject) {
      unawaited(_refuse(entry.value, buildError(entry.key)));
    }
  }

  /// Nothing was done with the request (it got a 401), so a write that opted
  /// into the outbox waits there for its user.
  Future<void> _refuse(ErrorInterceptorHandler handler, DioException error) async {
    final kept = await keepWrite?.call(error.requestOptions);
    if (kept != null) return handler.resolve(kept);
    handler.reject(error);
  }

  /// A waiting request whose refresh failed for a temporary reason. It is
  /// reported as a connection error (not 401), so the UI offers a retry
  /// instead of treating the user as logged out.
  DioException _createRefreshUnavailableException(
    DioException err,
    Object cause,
  ) {
    final type = cause is DioException && cause.response == null
        ? cause.type
        : DioExceptionType.connectionError;
    return DioException(
      requestOptions: err.requestOptions,
      type: type,
      error: cause,
      message: 'Token refresh unavailable; the session was kept.',
      stackTrace: err.stackTrace,
    );
  }

  /// A waiting request whose refresh found the session over.
  DioException _createSessionOverException(DioException err, Object cause) {
    if (_tokenCache.isSessionEnded) return _createUnauthorizedException(err);
    // Someone has signed in since: a 401 would end their session.
    return SessionGuard.isStale(err.requestOptions, _tokenCache)
        ? SessionGuard.error(err.requestOptions)
        : _createRefreshUnavailableException(err, cause);
  }

  DioException _createUnauthorizedException(DioException err) {
    return err.copyWith(
      response: Response(
        statusCode: HttpStatus.unauthorized,
        requestOptions: err.requestOptions,
      ),
      error: UnauthorizedException(),
      type: DioExceptionType.badResponse,
      message: 'Unauthorized',
      stackTrace: err.stackTrace,
    );
  }
}

/// The session ended (logout) while a refresh was running.
class _SessionEndedDuringRefresh implements Exception {
  const _SessionEndedDuringRefresh();
}
