import 'dart:convert';
import 'dart:typed_data';

import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_domain/services/i_performance_service.dart';
import 'package:core_error/core_error.dart';
import 'package:core_network_api/base_remote_data_source.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stubs Dio at the transport layer so the real request pipeline — including
/// Dio's own status-code handling and DioException construction — runs, rather
/// than mocking Dio itself and testing the mock.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter();

  int? statusCode;
  Object? body;
  DioExceptionType? throwType;
  Object? throwError;

  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);

    if (throwType != null || throwError != null) {
      throw DioException(
        requestOptions: options,
        type: throwType ?? DioExceptionType.unknown,
        error: throwError,
      );
    }

    final encoded = body == null ? '' : jsonEncode(body);
    return ResponseBody.fromString(
      encoded,
      statusCode ?? 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakeRestClient implements IRestClient {
  _FakeRestClient(this._dio);

  final Dio _dio;

  String? lastCustomUrl;
  bool? lastIsUpload;
  int downloadCalls = 0;

  @override
  Dio getDio({String? customUrl, bool isUpload = false}) {
    lastCustomUrl = customUrl;
    lastIsUpload = isUpload;
    return _dio;
  }

  @override
  Dio getDioForDownload() {
    downloadCalls++;
    return _dio;
  }
}

class _RecordingTrace implements PerformanceTrace {
  final Map<String, String> attributes = {};
  int stopCalls = 0;

  @override
  void putAttribute(String key, String value) => attributes[key] = value;

  @override
  void incrementMetric(String name, int value) {}

  @override
  Future<void> stop() async => stopCalls++;
}

class _RecordingPerformanceService implements IPerformanceService {
  final List<String> startedTraces = [];
  final List<_RecordingTrace> traces = [];

  @override
  PerformanceTrace startTrace(String name) {
    startedTraces.add(name);
    final trace = _RecordingTrace();
    traces.add(trace);
    return trace;
  }
}

/// BaseRemoteDataSource is abstract; this is the minimum concrete subclass.
class _TestDataSource extends BaseRemoteDataSource {
  _TestDataSource(super.restClient, {super.performanceService});
}

void main() {
  late _FakeAdapter adapter;
  late Dio dio;
  late _FakeRestClient restClient;
  late _RecordingPerformanceService perf;
  late _TestDataSource dataSource;

  setUp(() {
    adapter = _FakeAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    restClient = _FakeRestClient(dio);
    perf = _RecordingPerformanceService();
    dataSource = _TestDataSource(restClient, performanceService: perf);
  });

  group('successful responses', () {
    test('200 unwraps the "data" envelope', () async {
      adapter
        ..statusCode = 200
        ..body = {
          'data': {'id': 7, 'name': 'Alice'},
        };

      final result = await dataSource.get('/users');

      expect(result.data, {'id': 7, 'name': 'Alice'});
    });

    test('201 is treated as success like 200', () async {
      adapter
        ..statusCode = 201
        ..body = {
          'data': {'id': 8},
        };

      expect((await dataSource.post('/users')).data, {'id': 8});
    });

    test('204 yields a null payload without parsing a body', () async {
      adapter
        ..statusCode = 204
        ..body = null;

      expect((await dataSource.delete('/users/1')).data, isNull);
    });

    test('a 200 whose body is absent yields null data', () async {
      adapter
        ..statusCode = 200
        ..body = null;

      expect((await dataSource.get('/users')).data, isNull);
    });

    test('a 200 object that is not an envelope is returned as it is', () async {
      adapter
        ..statusCode = 200
        ..body = {'meta': 1};

      expect((await dataSource.get('/users')).data, {'meta': 1});
    });
  });

  group('HTTP verb routing', () {
    test('each verb reaches the adapter with the matching method', () async {
      adapter
        ..statusCode = 200
        ..body = {'data': null};

      await dataSource.get('/a');
      await dataSource.post('/b');
      await dataSource.put('/c');
      await dataSource.patch('/d');
      await dataSource.delete('/e');

      expect(
        adapter.requests.map((r) => '${r.method} ${r.path}'),
        ['GET /a', 'POST /b', 'PUT /c', 'PATCH /d', 'DELETE /e'],
      );
    });

    test('get forwards query parameters', () async {
      adapter
        ..statusCode = 200
        ..body = {'data': null};

      await dataSource.get('/users', params: {'page': 2});

      expect(adapter.requests.single.queryParameters, {'page': 2});
    });

    test('postUpload asks the client for the upload Dio', () async {
      adapter
        ..statusCode = 200
        ..body = {'data': null};

      await dataSource.postUpload('/files');

      expect(restClient.lastIsUpload, isTrue);
    });

    test('getWithCustomUrl passes the host through to the client', () async {
      adapter
        ..statusCode = 200
        ..body = {'data': null};

      await dataSource.getWithCustomUrl('https://cdn.test', '/f.json');

      expect(restClient.lastCustomUrl, 'https://cdn.test');
    });
  });

  group('error mapping', () {
    test('a 4xx envelope becomes ApiException with message, code and httpCode',
        () async {
      adapter
        ..statusCode = 422
        ..body = {
          'error': {'code': 'para.001', 'message': 'Invalid parameters'},
        };

      final error = await _captureApiException(() => dataSource.post('/users'));

      expect(error.message, 'Invalid parameters');
      expect(error.code, ApiCode.invalidParameters);
      expect(error.httpCode, 422);
    });

    test('a 5xx with an unparseable body still carries the status code',
        () async {
      adapter
        ..statusCode = 500
        ..body = 'gateway exploded';

      final error = await _captureApiException(() => dataSource.get('/users'));

      expect(error.httpCode, 500);
      // No envelope: the status decides, so the UI has a code to translate.
      expect(error.code, ApiCode.internalError);
    });

    test('a 404 without a server code gets notFound', () async {
      adapter
        ..statusCode = 404
        ..body = 'nope';

      final error = await _captureApiException(() => dataSource.get('/users'));

      expect(error.code, ApiCode.notFound);
      expect(error.httpCode, 404);
    });

    test('no connectivity, flagged by an interceptor, is a network error', () async {
      adapter.throwError = const NoConnectivityException();

      final error = await _captureApiException(() => dataSource.get('/x'));

      expect(error.code, ApiCode.networkError);
    });

    test('a pinning failure keeps its own type for SecurityFailure', () async {
      adapter.throwError = const SslPinningException(host: 'h', fingerprint: 'f');

      await expectLater(
        dataSource.get('/x'),
        throwsA(isA<SslPinningException>()),
      );
    });

    test(
      'a connection failure maps to ApiCode.networkError — the UI needs to '
      'tell "you are offline" apart from "the server rejected this"',
      () async {
        adapter.throwType = DioExceptionType.connectionError;

        final error = await _captureApiException(() => dataSource.get('/x'));

        expect(error.code, ApiCode.networkError);
        expect(error.httpCode, isNull);
      },
    );

    test('each timeout type also maps to networkError', () async {
      for (final type in [
        DioExceptionType.connectionTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.sendTimeout,
      ]) {
        adapter
          ..requests.clear()
          ..throwType = type;

        final error = await _captureApiException(() => dataSource.get('/x'));
        expect(error.code, ApiCode.networkError, reason: '$type');
      }
    });

    test('a cancelled request is reported as cancelled', () async {
      adapter.throwType = DioExceptionType.cancel;

      final error = await _captureApiException(() => dataSource.get('/x'));

      expect(error.code, ApiCode.requestCancelled);
      expect(error.httpCode, isNull);
    });

    test('a responseless failure of another type maps to a bare ApiException',
        () async {
      adapter.throwType = DioExceptionType.badCertificate;

      final error = await _captureApiException(() => dataSource.get('/x'));

      expect(error.code, isNull);
      expect(error.httpCode, isNull);
    });

    test('options reach the request, so features need no raw Dio', () async {
      adapter
        ..statusCode = 200
        ..body = {'data': <String, dynamic>{}, 'error': null};

      await dataSource.post(
        '/orders',
        data: {'a': 1},
        options: Options(
          headers: {'x-demo': '1'},
          extra: {'offline_write': true, 'outbox_group': 'g1'},
        ),
      );

      final sent = adapter.requests.single;
      expect(sent.headers['x-demo'], '1');
      expect(sent.extra['offline_write'], isTrue);
      expect(sent.extra['outbox_group'], 'g1');
    });

    test('an open circuit surfaces as serviceUnavailable', () async {
      adapter.throwError = CircuitOpenException('example.test');

      final error = await _captureApiException(() => dataSource.get('/x'));

      expect(error.code, ApiCode.serviceUnavailable);
    });

    test(
      'an UnauthorizedException carried on a DioException stays an '
      'UnauthorizedException — the session-expiry path keys off this type, so '
      'flattening it into a generic ApiException would break sign-out',
      () async {
        adapter.throwError = UnauthorizedException();

        await expectLater(
          dataSource.get('/x'),
          throwsA(isA<UnauthorizedException>()),
        );
      },
    );

    test('a JSON list at the root of a 200 is returned as the data', () async {
      adapter
        ..statusCode = 200
        ..body = [1, 2, 3];

      expect((await dataSource.get('/x')).data, [1, 2, 3]);
    });
  });

  group('writes queued in the outbox (M7)', () {
    test('a queued 202 becomes a typed QueuedOfflineException, not a server error', () async {
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              statusCode: 202,
              data: {'status': 'queued_offline', 'idempotency_key': 'k-1'},
              extra: {'queued_offline': true, 'idempotency_key': 'k-1'},
            ),
          ),
        ),
      );

      await expectLater(
        dataSource.post('/notes', data: {'text': 'hi'}),
        throwsA(
          isA<QueuedOfflineException>().having((e) => e.idempotencyKey, 'idempotencyKey', 'k-1'),
        ),
      );
      expect(adapter.requests, isEmpty, reason: 'nothing reached the network');
    });

    test('a plain 202 from the server is still not mistaken for a queued write', () async {
      adapter
        ..statusCode = 202
        ..body = {'data': null};

      // A server's own 202 Accepted is a success, not a queued write (and no
      // longer an ApiException either).
      final res = await dataSource.post('/notes');
      expect(res.data, isNull);
    });
  });

  group('performance tracing', () {
    test('a successful call starts, marks and stops its trace', () async {
      adapter
        ..statusCode = 200
        ..body = {'data': null};

      await dataSource.get('/users');

      expect(perf.startedTraces, ['GET /users']);
      expect(perf.traces.single.attributes['status'], 'success');
      expect(perf.traces.single.stopCalls, 1);
    });

    test(
      'a failing call still stops its trace and marks it as an error — the '
      'stop lives in a finally, so a leaked trace would mean the failure path '
      'never reports timings',
      () async {
        adapter.throwType = DioExceptionType.connectionError;

        await _captureApiException(() => dataSource.get('/users'));

        expect(perf.traces.single.attributes['status'], 'error');
        expect(perf.traces.single.stopCalls, 1);
      },
    );

    test('traces are named per verb and path', () async {
      adapter
        ..statusCode = 200
        ..body = {'data': null};

      await dataSource.post('/orders');
      await dataSource.postUpload('/files');

      expect(perf.startedTraces, ['POST /orders', 'UPLOAD /files']);
    });

    test('the service is optional — no tracing configured still works',
        () async {
      final untraced = _TestDataSource(restClient);
      adapter
        ..statusCode = 200
        ..body = {
          'data': {'ok': true},
        };

      expect((await untraced.get('/users')).data, {'ok': true});
    });
  });
}

Future<ApiException> _captureApiException(Future<void> Function() call) async {
  try {
    await call();
  } on ApiException catch (e) {
    return e;
  }
  fail('expected an ApiException');
}
