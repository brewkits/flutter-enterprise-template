import 'dart:convert';

import 'package:core_network/interceptor/mock_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Network implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async =>
      ResponseBody.fromString('"network"', 200, headers: {'content-type': ['application/json']});
}

void main() {
  test('answers from the asset of the same path, else from the network', () async {
    final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final asset = utf8.decode(message!.buffer.asUint8List());
      return asset == 'assets/mock_responses/GET/v1/home.json'
          ? ByteData.sublistView(utf8.encode('{"from":"asset"}'))
          : null;
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    rootBundle.clear();

    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = _Network()
      ..interceptors.add(MockInterceptor());
    expect((await dio.get<dynamic>('/v1/home')).data, {'from': 'asset'});
    expect((await dio.get<dynamic>('/v1/other')).data, 'network');
    expect((await dio.post<dynamic>('/v1/home')).data, 'network');
  });
}
