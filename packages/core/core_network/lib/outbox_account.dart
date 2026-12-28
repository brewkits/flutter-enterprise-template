import 'dart:async';
import 'dart:io';

import 'package:core_domain/storage/storage_key.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network/interceptor/session_guard.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:uuid/uuid.dart';

/// Whose session the offline outbox currently writes and sends for.
///
/// Every queued row is stamped with [active] (`outbox_items.account_id`), and
/// `OutboxSyncWorker` only sends the rows of the account signed in now. Rows
/// that a session queued before it ended (the server rejected its refresh
/// token, say) are kept and sent once that same account signs in again —
/// never with the next account's token.
///
/// The value lives in [StorageKey.outboxAccount], so the background isolate
/// sees the same one. A login records `user:<id>` ([accountForUser]); a
/// session that never said who it is gets a random `session:<uuid>` the
/// first time it is needed. The key is cleared with the session
/// (`LocalStorage.clearSession`).
@lazySingleton
class OutboxAccount {
  OutboxAccount(this._storage, this._tokenCache);

  final LocalStorage _storage;
  final TokenCache _tokenCache;

  Future<String?>? _pending;

  /// What [active] last answered, and for which token.
  ({int epoch, String token, String account})? _last;

  /// The session [active] answers for. Read it before calling [active]: a
  /// request stamped with it (`SessionGuard.epochExtra`) is refused if the
  /// session ends in between.
  int get sessionEpoch => _tokenCache.sessionEpoch;

  /// Whether [error] is the answer to a request whose session has ended: it
  /// was stopped on the device, or the server refused its token (401) after
  /// the logout. Either way nothing was done, and the request still belongs
  /// to the user who made it.
  bool isFromEndedSession(DioException error) {
    if (error.error is SessionChangedException) return true;
    final epoch = error.requestOptions.extra[SessionGuard.epochExtra];
    return error.response?.statusCode == HttpStatus.unauthorized && epoch != null && epoch != sessionEpoch;
  }

  /// The value a login of user [id] records in [StorageKey.outboxAccount].
  static String accountForUser(Object id) => 'user:$id';

  /// The account of the signed-in session, or `null` when no session is
  /// active (ended, or no access token): then nothing may be sent.
  Future<String?> active() => _pending ??= _resolve().whenComplete(() => _pending = null);

  Future<String?> _resolve() async {
    // The token and the account are two reads. Read again when the session
    // changed in between, or they could belong to different users.
    for (var attempt = 0; attempt < 3; attempt++) {
      if (_tokenCache.isSessionEnded) return null;
      final epoch = _tokenCache.sessionEpoch;
      final cold = _tokenCache.accessToken == null;
      final account = await _storage.read<String>(StorageKey.outboxAccount);
      final token = await _tokenCache.loadOnce(
        () => _storage.read<String>(StorageKey.userAccessToken),
      );
      if (cold && await _storage.read<String>(StorageKey.outboxAccount) != account) continue;
      if (_tokenCache.sessionEpoch != epoch) continue;
      if (token == null || token.isEmpty) return null;
      if (!await _belongTogether(epoch, token, account)) return null;
      if (_tokenCache.sessionEpoch != epoch) continue;

      final result = account != null && account.isNotEmpty ? account : 'session:${const Uuid().v4()}';
      if (result != account) await _storage.write(StorageKey.outboxAccount, result);
      _last = (epoch: epoch, token: token, account: result);
      return result;
    }
    return null;
  }

  /// Whether the cached [token] is still the token of the stored [account].
  ///
  /// The background isolate keeps its own token in memory. When the app signs
  /// someone else in meanwhile, storage names the new account while the old
  /// token is still cached here; sending with that pair would mix them up.
  Future<bool> _belongTogether(int epoch, String token, String? account) async {
    final last = _last;
    if (last == null || last.epoch != epoch || last.token != token || last.account == account) return true;
    return await _storage.read<String>(StorageKey.userAccessToken) == token;
  }
}
