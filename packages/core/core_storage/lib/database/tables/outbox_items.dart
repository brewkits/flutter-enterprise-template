import 'package:drift/drift.dart';

/// The queue of writes made while offline.
class OutboxItems extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Endpoint path (e.g. '/api/v1/profile')
  TextColumn get path => text()();

  /// HTTP Method (POST, PUT, DELETE, PATCH)
  TextColumn get method => text()();

  /// JSON-encoded request body
  TextColumn get payload => text().nullable()();

  /// One of:
  ///  - 'pending'     : waiting to be sent
  ///  - 'syncing'     : claimed by the worker named in [lockedBy] until
  ///                    [lockedUntil]. A row whose lease has run out (its
  ///                    worker was killed) can be claimed again.
  ///  - 'failed'      : transient failure, will be retried after `nextRetryAt`
  ///  - 'rejected'    : the server permanently refused it (4xx). Kept, NOT
  ///                    deleted, so the user/support can see and act on it.
  ///  - 'dead_letter' : transient failures exhausted the retry budget
  ///  - 'cancelled'   : never sent, because an earlier row of the same
  ///                    [groupKey] was `rejected` or `dead_letter` (for example
  ///                    the payment of an order the server refused)
  TextColumn get status => text().withDefault(const Constant('pending'))();

  IntColumn get retryCount => integer().withDefault(const Constant(0))();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  DateTimeColumn get nextRetryAt => dateTime().nullable()();

  /// Stable idempotency key (UUID v4) assigned at creation time.
  /// Passed to [IdempotencyInterceptor] via request extras so that retries
  /// of the same outbox item always carry the same key, preventing
  /// duplicate server-side mutations.
  TextColumn get idempotencyKey => text().nullable()();

  /// Trace id of the user action that made the request.
  TextColumn get traceId => text().nullable()();

  /// Short description of the most recent failure (HTTP status / server error
  /// code / exception). Shown on the support screen; never contains the body.
  TextColumn get lastError => text().nullable()();

  /// Id of the worker (one per isolate) that has claimed this row while it is
  /// `syncing`. Two isolates can run a worker at once (the app and the
  /// background task), so a row is claimed with a conditional update and only
  /// its owner may finish it.
  TextColumn get lockedBy => text().nullable()();

  /// When the claim in [lockedBy] expires. After this, another worker may
  /// claim the row, because its owner is assumed dead.
  DateTimeColumn get lockedUntil => dateTime().nullable()();

  /// JSON object of the request's query parameters, replayed with it.
  TextColumn get queryParameters => text().nullable()();

  /// JSON object of the caller's own request headers, replayed with it.
  /// Headers that interceptors add again on replay (auth, signature, trace,
  /// device info) are not stored.
  TextColumn get headers => text().nullable()();

  /// Optional dependency group (request extra `outbox_group`). Rows of one
  /// group depend on each other in order: when one is `rejected` or ends in
  /// `dead_letter`, the later open rows of the group are `cancelled` instead
  /// of sent, and a new request of a group that still has open rows is queued
  /// behind them instead of overtaking them.
  TextColumn get groupKey => text().nullable()();

  /// Optional notice (request extra `outbox_notice`, JSON of
  /// `OutboxNotice`): shown as a local notification when the worker delivers
  /// this row, also from the background task, e.g. "Shift closed and sent".
  /// Only kept for a request that was queued; one delivered at once has a
  /// screen to tell the user.
  TextColumn get notice => text().nullable()();

  /// The account whose session queued this row (`StorageKey.outboxAccount`).
  /// The worker only sends rows of the session that is signed in, so a row
  /// queued by one account is never sent with another account's token; it
  /// waits until its own account signs in again. Null for rows queued before
  /// schema 8, which are sent by the next session as before.
  TextColumn get accountId => text().nullable()();

  /// Optional purpose (request extra `outbox_purpose`), e.g.
  /// `habit-tracking`. When the user turns the purpose off
  /// (`OutboxPurposes.turnOff`), its rows are deleted and no new ones are
  /// accepted.
  TextColumn get purpose => text().nullable()();
}
