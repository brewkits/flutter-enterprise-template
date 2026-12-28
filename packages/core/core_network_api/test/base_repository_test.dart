import 'package:core_domain/core_domain.dart';
import 'package:core_error/core_error.dart';
import 'package:core_network_api/base_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repo extends BaseRepository {}

void main() {
  final repo = _Repo();

  test('a write queued in the outbox becomes a QueuedFailure', () async {
    final result = await repo.executeApi<int>(
      () async => throw const QueuedOfflineException(idempotencyKey: 'k-1'),
    );

    final failure = result.when(success: (_) => null, failure: (f) => f);
    expect(failure, isA<QueuedFailure>().having((f) => f.idempotencyKey, 'idempotencyKey', 'k-1'));
  });

  test('an ApiException still becomes a ServerFailure', () async {
    final result = await repo.executeApi<int>(() async => throw ApiException(message: 'x', httpCode: 500));

    expect(result.when(success: (_) => null, failure: (f) => f), isA<ServerFailure>());
  });

  AppFailure? failureOf(Result<int> r) => r.when(success: (_) => null, failure: (f) => f);

  // Regression (N1): the session ending became UnexpectedFailure with the
  // exception's toString() as the message, and never reached sign-out.
  test('the session ending becomes an AuthFailure', () async {
    final result = await repo.executeApi<int>(() async => throw UnauthorizedException());

    expect(failureOf(result), isA<AuthFailure>());
  });

  test('a 404 carries notFound for the UI, not English text', () async {
    final result = await repo.executeApi<int>(
      () async => throw ApiException(message: 'Server says no', httpCode: 404),
    );

    final f = failureOf(result)!;
    expect(f.code, ApiCode.notFound);
    expect(f.message, isEmpty);
  });

  // Regression (N2): only Exceptions were caught, so a TypeError from a bad
  // JSON cast escaped the repository.
  test('an Error is a Failure too, without its developer text', () async {
    final result = await repo.executeApi<int>(() async => throw TypeError());

    final f = failureOf(result)!;
    expect(f, isA<UnexpectedFailure>());
    expect(f.message, isEmpty);
  });
}
