import 'dart:typed_data';

import 'package:core_error/core_error.dart';
import 'package:core_network/interceptor/circuit_breaker_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers each request with the next status in [statuses].
class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.statuses);

  final List<int> statuses;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      ResponseBody.fromString('{}', statuses[calls++], headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

void main() {
  Future<Object?> send(Dio dio) async {
    try {
      return (await dio.get<dynamic>('/items')).statusCode;
    } on DioException catch (e) {
      return e.error is CircuitOpenException ? 'open' : e.response?.statusCode;
    }
  }

  Dio dio(List<int> statuses) => Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = _ScriptedAdapter(statuses)
    ..interceptors.add(CircuitBreakerInterceptor(failureThreshold: 3));

  test('only consecutive failures open the circuit: a success starts the count again', () async {
    final client = dio([500, 500, 200, 500, 500, 200, 500, 500, 200]);

    final results = [for (var i = 0; i < 9; i++) await send(client)];

    expect(results, [500, 500, 200, 500, 500, 200, 500, 500, 200]);
  });

  test('a client error also shows the server is answering', () async {
    final client = dio([500, 500, 404, 500, 500, 200]);

    final results = [for (var i = 0; i < 6; i++) await send(client)];

    expect(results, [500, 500, 404, 500, 500, 200]);
  });

  test('failures in a row still open it', () async {
    final client = dio([500, 500, 500, 200]);

    final results = [for (var i = 0; i < 4; i++) await send(client)];

    expect(results, [500, 500, 500, 'open']);
  });
}
