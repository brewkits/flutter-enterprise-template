import 'package:core_network/interceptor/offline_write_interceptor.dart';
import 'package:core_network/outbox_account.dart';
import 'package:core_storage/database/daos/outbox_dao.dart';
import 'package:dio/dio.dart';

/// Refuses a request whose purpose the user turned off (`OutboxPurposes`).
///
/// It runs after everything that can wait (a token refresh, signing) and
/// again for each retry, which goes through the whole chain. A check only
/// when the row is taken from the outbox would miss a purpose turned off
/// while that request waits for its next attempt.
class OutboxPurposeGuard extends Interceptor {
  OutboxPurposeGuard(this._outboxDao, this._account);

  final OutboxDao _outboxDao;
  final OutboxAccount _account;

  /// Request extra: the outbox row a request is sent from, and the worker
  /// that claimed it. The row itself is looked up, not only the setting: one
  /// turned off and on again removed the row all the same.
  static const claimExtra = 'outbox_claim';

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    final purpose = options.extra[OfflineWriteInterceptor.purposeExtra];
    if (purpose == null) return handler.next(options);
    try {
      if (purpose is! String) throw ArgumentError.value(purpose, OfflineWriteInterceptor.purposeExtra, 'must be a String');
      final claim = options.extra[claimExtra];
      final refused = claim is ({int id, String owner})
          ? !await _outboxDao.holdsClaim(claim.id, claim.owner)
          : await _outboxDao.isPurposeOff(purpose, account: await _account.active());
      if (!refused) return handler.next(options);
      handler.reject(error(options, purpose), true);
    } on Object catch (e) {
      // Not known to be allowed: not sent. As a connection error, so a queued
      // row is tried again.
      handler.reject(
        DioException(requestOptions: options, type: DioExceptionType.connectionError, error: e),
        true,
      );
    }
  }

  static DioException error(RequestOptions options, String purpose) => DioException(
    requestOptions: options,
    type: DioExceptionType.cancel,
    error: OutboxPurposeOffException(purpose),
    message: 'The purpose "$purpose" is turned off.',
  );
}
