import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_domain/result/app_failure.dart';
import 'package:core_domain/result/result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const failure = NetworkFailure();

  group('Success', () {
    const result = Result<int>.success(2);

    test('exposes its data and chains', () async {
      expect(result.isSuccess, isTrue);
      expect(result.isFailure, isFalse);
      expect(result.getOrThrow(), 2);
      expect(result.getOrElse((_) => -1), 2);
      expect(result.when(success: (d) => 'ok $d', failure: (_) => 'no'), 'ok 2');
      expect(result.map((d) => d * 10), const Result<int>.success(20));
      expect(
        await result.flatMap((d) async => Result<String>.success('#$d')),
        const Result<String>.success('#2'),
      );
    });
  });

  group('Failure', () {
    const result = Result<int>.failure(failure);

    test('keeps its failure through map and flatMap, never calling them', () async {
      var called = false;
      expect(result.isFailure, isTrue);
      expect(result.getOrElse((f) => f is NetworkFailure ? -1 : 0), -1);
      expect(result.when(success: (_) => 'ok', failure: (f) => f.code), ApiCode.networkError);
      expect(result.map((d) { called = true; return d; }), const Result<int>.failure(failure));
      expect(
        await result.flatMap((d) async { called = true; return Result<int>.success(d); }),
        const Result<int>.failure(failure),
      );
      expect(called, isFalse);
    });

    test('getOrThrow says what failed', () {
      expect(result.getOrThrow, throwsA(isA<StateError>()));
    });
  });

  test('failures compare by value, with their own extra fields', () {
    expect(const AuthFailure(), const AuthFailure());
    expect(
      const QueuedFailure(idempotencyKey: 'a'),
      isNot(const QueuedFailure(idempotencyKey: 'b')),
    );
    expect(
      const ServerFailure(message: 'x', statusCode: '500'),
      isNot(const ServerFailure(message: 'x', statusCode: '502')),
    );
  });
}
