import 'package:core_network/outbox_account.dart';
import 'package:core_storage/database/app_database.dart';
import 'package:injectable/injectable.dart';

/// Lets a user turn off everything sent for one purpose, such as a habit
/// tracker or location history, including what still waits in the outbox.
///
/// Name the purpose on each request (`OfflineWriteInterceptor.purposeExtra`):
///
/// ```dart
/// post('/v1/check-ins', body, options: Options(extra: {
///   'offline_write': true,
///   OfflineWriteInterceptor.purposeExtra: 'habit-tracking',
/// }));
///
/// await di<OutboxPurposes>().turnOff('habit-tracking');
/// ```
///
/// Once [turnOff] completes, no request of that purpose starts any more, not
/// even a retry, and nothing of it can be queued: it fails as cancelled with
/// an `OutboxPurposeOffException`. A request this isolate is sending from the
/// outbox at that moment is cancelled. What has already left the device
/// cannot be taken back (ADR-025).
///
/// The choice belongs to the signed-in account and survives a logout. It is
/// kept in the local database, which can be lost (account deletion, a file
/// that cannot be decrypted), so the app's own setting stays the source of
/// truth: apply it again after each sign-in. Both calls can be repeated.
@lazySingleton
class OutboxPurposes {
  OutboxPurposes(this._db, {OutboxAccount? account}) : _account = account;

  final LocalDatabase _db;
  final OutboxAccount? _account;

  /// Turns [purpose] off and removes its rows, in every state. Returns how
  /// many were removed.
  ///
  /// Later rows of the same dependency group that have another purpose are
  /// cancelled, as after a refusal: they relied on the removed ones.
  ///
  /// Throws a [StateError] when nobody is signed in: whose rows to remove is
  /// not known then, and doing nothing would look like success.
  Future<int> turnOff(String purpose) async =>
      _db.outboxDao.turnOffPurpose(purpose, account: await _signedIn());

  /// Allows [purpose] again. What [turnOff] removed does not come back.
  Future<void> turnOn(String purpose) async =>
      _db.outboxDao.turnOnPurpose(purpose, account: await _signedIn());

  Future<bool> isOff(String purpose) async =>
      _db.outboxDao.isPurposeOff(purpose, account: await _signedIn());

  Future<String?> _signedIn() async {
    final account = _account;
    if (account == null) return null;
    return await account.active() ?? (throw StateError('OutboxPurposes: nobody is signed in'));
  }
}
