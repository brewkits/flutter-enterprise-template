import 'dart:async';

import 'package:core_domain/domain/session_signing_key.dart';
import 'package:injectable/injectable.dart';

/// In-memory cache for the current access token with a cold-start gate.
///
/// Keeps the access token in Dart memory after the first read so that
/// HeaderInterceptor can attach it without blocking I/O on every request.
///
/// Cold-start race: concurrent requests that arrive before the first token
/// load all await the same [Completer] — only one storage read is issued.
///
/// **After [invalidate]** nothing is read from storage again until [set]
/// hands over the next session's token. Every path that ends a session calls
/// [invalidate] *before* it clears storage (so no request can go out with the
/// old token if clearing fails); a request arriving in between used to read
/// the old token back from storage and cache it again, signing the user
/// back in as the previous account. For the same reason a load that was
/// already in flight when [set] or [invalidate] ran is discarded.
@lazySingleton
class TokenCache {
  String? _accessToken;
  Completer<String?>? _initCompleter;

  /// Bumped by [set] and [invalidate], so a storage read that started
  /// before either can tell that its result is stale.
  int _version = 0;

  bool _sessionEnded = false;
  int _sessionEpoch = 0;

  /// The cached access token, or `null` if not yet loaded / invalidated.
  String? get accessToken => _accessToken;

  /// True from [invalidate] until [set] receives the next session's token.
  /// While true, [loadOnce] and [loadSigningKeyOnce] do not read storage.
  bool get isSessionEnded => _sessionEnded;

  /// Changes each time a session ends ([invalidate]); a token refresh does
  /// not change it. Lets work that spans an await (a token refresh) check
  /// that the session it started in is still the current one.
  int get sessionEpoch => _sessionEpoch;

  /// Returns the cached token immediately, or loads it exactly once via
  /// [loader] if the cache is cold.
  Future<String?> loadOnce(Future<String?> Function() loader) async {
    if (_accessToken != null) return _accessToken;
    if (_sessionEnded) return null;

    final pending = _initCompleter;
    if (pending != null) return pending.future;

    final completer = Completer<String?>();
    _initCompleter = completer;
    final version = _version;
    try {
      final token = await loader();
      // A set()/invalidate() while loading wins over the stale read.
      final String? result;
      if (version == _version) {
        _accessToken = token;
        result = token;
      } else {
        result = _accessToken;
      }
      completer.complete(result);
      return result;
    } on Object catch (e, stackTrace) {
      // Errors as well as Exceptions: a waiter must never be left hanging.
      completer
        ..completeError(e, stackTrace)
        ..future.ignore();
      rethrow;
    } finally {
      if (identical(_initCompleter, completer)) _initCompleter = null;
    }
  }

  /// Updates the in-memory cache. Called after login and after a successful
  /// token refresh; a non-null token starts the next session after
  /// [invalidate].
  void set(String? token) {
    _accessToken = token;
    _version++;
    if (token != null && _sessionEnded) {
      _sessionEnded = false;
      _sessionStarts.add(null);
    }
  }

  final _sessionStarts = StreamController<void>.broadcast();

  /// Fires when [set] starts a session after one ended: a sign-in after a
  /// logout or an expired session, not a token refresh. The outbox worker
  /// sends the writes that waited for an account as soon as it signs in.
  Stream<void> get sessionStarts => _sessionStarts.stream;

  // ── Session signing key ────────────────────────────────────────────────────
  //
  // Kept next to the access token so every path that ends a session (all of
  // them call [invalidate]) also forgets the key that signs its requests.

  SessionSigningKey? _signingKey;
  bool _signingKeyLoaded = false;
  Future<SessionSigningKey?>? _signingKeyLoad;

  /// The session's signing key, loaded once via [loader] when the cache is
  /// cold. A failed load is not cached, so the next request tries again.
  Future<SessionSigningKey?> loadSigningKeyOnce(
    Future<SessionSigningKey?> Function() loader,
  ) async {
    if (_signingKeyLoaded) return _signingKey;
    if (_sessionEnded) return null;
    final pending = _signingKeyLoad;
    if (pending != null) return pending;
    final load = loader();
    _signingKeyLoad = load;
    try {
      final key = await load;
      // A set()/invalidate() while loading wins over the stale read.
      if (identical(_signingKeyLoad, load)) {
        _signingKey = key;
        _signingKeyLoaded = true;
      }
      if (_signingKeyLoaded) return _signingKey;
      // Invalidated while loading: the key read belongs to the ended session.
      return _sessionEnded ? null : key;
    } finally {
      if (identical(_signingKeyLoad, load)) _signingKeyLoad = null;
    }
  }

  /// Replaces the cached signing key (after login or a refresh that issued
  /// one).
  void setSigningKey(SessionSigningKey? key) {
    _signingKey = key;
    _signingKeyLoaded = true;
    _signingKeyLoad = null;
  }

  /// Clears the cached token and signing key and ends the session: storage
  /// is not read again until [set] receives the next session's token. Call
  /// on logout or session expiry, before clearing storage.
  void invalidate() {
    _accessToken = null;
    _version++;
    _sessionEnded = true;
    _sessionEpoch++;
    _initCompleter = null;
    _signingKey = null;
    _signingKeyLoaded = false;
    _signingKeyLoad = null;
  }
}
