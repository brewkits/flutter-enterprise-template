
import 'package:core_domain/logging/core_log.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_error/failure_mapper.dart';

abstract class BaseRepository {
  /// Executes an API call and wraps the response in a [Result].
  ///
  /// Whatever the call throws, an `Error` included, becomes an [AppFailure]
  /// through `failureFrom` (core_error), so every repository maps failures
  /// the same way and the UI always gets a code it can translate. A failure
  /// that is not an outbox hand-off is logged.
  ///
  /// Logs via `CoreLog` rather than `Log` from flutter_base_core:
  /// that package depends on this one, so importing it here would invert the
  /// layering into a cycle. Sibling `base_remote_data_source.dart` logs the
  /// same way.
  Future<Result<T>> executeApi<T>(Future<T> Function() call) async {
    try {
      final result = await call();
      return Result.success(result);
    } on Object catch (e, s) {
      final failure = failureFrom(e);
      if (failure is! QueuedFailure) {
        CoreLog.log(
          '${failure.runtimeType} (${failure.code?.code ?? 'no code'})',
          name: 'BaseRepository',
          level: failure is UnexpectedFailure ? 1000 : 900,
          error: e,
          stackTrace: s,
        );
      }
      return Result.failure(failure);
    }
  }
}
