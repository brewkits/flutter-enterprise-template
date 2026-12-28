import 'dart:async';

import 'package:core_storage/database/app_database.dart';
import 'package:core_utils/log_util.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// Lets one isolate at a time refresh the access token.
///
/// The app and the background sync share the stored refresh token. A backend
/// that rotates it treats a second use as theft and revokes the session, so
/// two refreshes at once signed the user out. A file lock would not help:
/// both isolates are in one process.
///
/// The lease is short and renewed while held, so one left by a killed app
/// blocks the next start for [duration] at most.
class TokenRefreshLease {
  TokenRefreshLease(
    this._db, {
    this.duration = const Duration(seconds: 15),
    this.maxWait = const Duration(seconds: 20),
    this.pollInterval = const Duration(milliseconds: 100),
  });

  final LocalDatabase _db;
  final Duration duration;

  /// How long [acquire] waits for another holder.
  final Duration maxWait;
  final Duration pollInterval;

  static const _name = 'token_refresh';
  final String _owner = const Uuid().v4();

  /// Waits for the lease and returns the function that releases it.
  ///
  /// Throws a [TimeoutException] when another isolate keeps it longer than
  /// [maxWait]. When the database cannot be used, the refresh goes ahead
  /// without a lease: no refresh at all would be worse.
  Future<Future<void> Function()> acquire() async {
    final waited = Stopwatch()..start();
    try {
      while (!await _take()) {
        if (waited.elapsed >= maxWait) {
          throw TimeoutException('Another isolate is refreshing the token', maxWait);
        }
        await Future<void>.delayed(pollInterval);
      }
    } on TimeoutException {
      rethrow;
    } on Object catch (e) {
      Log.w('TokenRefreshLease: unavailable, refreshing without it: $e');
      return () async {};
    }

    final renewal = Timer.periodic(duration ~/ 3, (_) async {
      try {
        await _take();
      } on Object catch (e) {
        Log.w('TokenRefreshLease: could not renew: $e');
      }
    });
    return () async {
      renewal.cancel();
      try {
        await _db.customUpdate(
          'DELETE FROM isolate_leases WHERE name = ? AND owner = ?',
          variables: [Variable.withString(_name), Variable.withString(_owner)],
        );
      } on Object catch (e) {
        Log.w('TokenRefreshLease: could not release: $e');
      }
    };
  }

  /// Takes or renews the lease. One statement, so it is atomic across
  /// connections. An expiry further ahead than any holder sets one means that
  /// the device clock was moved back; waiting for it could take hours.
  Future<bool> _take() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final changed = await _db.customUpdate(
      'INSERT INTO isolate_leases (name, owner, expires_at) VALUES (?1, ?2, ?3) '
      'ON CONFLICT (name) DO UPDATE SET owner = excluded.owner, expires_at = excluded.expires_at '
      'WHERE owner = excluded.owner OR expires_at < ?4 OR expires_at > ?5',
      variables: [
        Variable.withString(_name),
        Variable.withString(_owner),
        Variable.withInt(now + duration.inMilliseconds),
        Variable.withInt(now),
        Variable.withInt(now + 2 * duration.inMilliseconds),
      ],
    );
    return changed == 1;
  }
}
