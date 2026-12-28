import 'dart:convert';
import 'dart:typed_data';

import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_error/core_error.dart';
import 'package:core_network_api/core_network_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  int status = 200;
  Object? body;
  String? raw;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    raw ?? (body == null ? '' : jsonEncode(body)),
    status,
    headers: {
      Headers.contentTypeHeader: [if (raw == null) Headers.jsonContentType else 'text/html'],
    },
  );

  @override
  void close({bool force = false}) {}
}

class _Client implements IRestClient {
  _Client(this.dio);
  final Dio dio;
  @override
  Dio getDio({String? customUrl, bool isUpload = false}) => dio;
  @override
  Dio getDioForDownload() => dio;
}

class _Source extends BaseRemoteDataSource {
  _Source(super.client, {super.envelope});
}

void main() {
  late _Adapter adapter;
  late _Client client;

  setUp(() {
    adapter = _Adapter();
    client = _Client(Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = adapter);
  });

  tearDown(() => BaseRemoteDataSource.defaultEnvelope = const DataErrorEnvelope());

  group('DataErrorEnvelope (default)', () {
    test('unwraps data', () async {
      adapter.body = {'data': {'id': 1}};
      expect((await _Source(client).get('/a')).data, {'id': 1});
    });

    test('reads the error code from the envelope', () async {
      adapter
        ..status = 409
        ..body = {'error': {'code': 'reso.001', 'message': 'dup'}};
      await expectLater(
        _Source(client).get('/a'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', ApiCode.duplicateError)),
      );
    });

    test('a body that is not JSON is still rejected', () async {
      adapter.raw = '<html>proxy</html>';
      await expectLater(_Source(client).get('/a'), throwsA(isA<ApiException>()));
    });
  });

  group('PlainEnvelope', () {
    test('the body is the data, a list too', () async {
      adapter.body = [{'id': 1}, {'id': 2}];
      expect((await _Source(client, envelope: const PlainEnvelope()).get('/a')).data, hasLength(2));
    });

    test('a {data: ...} object is not unwrapped', () async {
      adapter.body = {'data': 1};
      expect((await _Source(client, envelope: const PlainEnvelope()).get('/a')).data, {'data': 1});
    });

    test('reads code and message at the root of an error body', () async {
      adapter
        ..status = 422
        ..body = {'code': 'shop.001', 'message': 'Sold out'};
      await expectLater(
        _Source(client, envelope: const PlainEnvelope()).get('/a'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code?.code, 'code', 'shop.001')
              .having((e) => e.message, 'message', 'Sold out')
              .having((e) => e.httpCode, 'httpCode', 422),
        ),
      );
    });

    test('an error body without code or message falls back to the status', () async {
      adapter
        ..status = 404
        ..body = {'detail': 'nope'};
      await expectLater(
        _Source(client, envelope: const PlainEnvelope()).get('/a'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', ApiCode.notFound)),
      );
    });
  });

  test('defaultEnvelope applies to every data source without its own', () async {
    BaseRemoteDataSource.defaultEnvelope = const PlainEnvelope();
    adapter.body = {'data': 1};
    expect((await _Source(client).get('/a')).data, {'data': 1});
    expect((await _Source(client, envelope: const DataErrorEnvelope()).get('/a')).data, 1);
  });
}
