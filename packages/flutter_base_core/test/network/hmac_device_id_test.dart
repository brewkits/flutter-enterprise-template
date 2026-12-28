import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:get_it/get_it.dart';
import 'package:flutter_base_core/network/interceptor/hmac_interceptor.dart';
import 'package:flutter_base_core/storage/local_storage/local_storage.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

final GetIt di = GetIt.instance;

/// Signs every request, never leaves one hanging, whatever the device id
/// lookup runs into.
class _Handler extends RequestInterceptorHandler {
  RequestOptions? passed;
  DioException? rejected;

  @override
  void next(RequestOptions requestOptions) => passed = requestOptions;

  @override
  void reject(DioException error, [bool callFollowingErrorInterceptor = false]) =>
      rejected = error;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    environment = Environment();
    // No hardware id on this device.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_udid'),
          (call) async => throw PlatformException(code: 'unavailable'),
        );
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_udid'), null);
  });

  test('no hardware id: one made on first use is kept and used again', () async {
    final storage = InMemoryLocalStorage();
    di.registerSingleton<LocalStorage>(storage);
    addTearDown(() => di.unregister<LocalStorage>());

    Future<Object?> idSent() async {
      final handler = _Handler();
      await HmacInterceptor().onRequest(RequestOptions(path: '/v1/cards'), handler);
      return handler.passed!.headers['X-Device-ID'];
    }

    final first = await idSent();
    expect(await storage.read<String>(StorageKey.uniqueDeviceKey), startsWith('persistent_fallback_'));
    expect(await idSent(), first);
  });

  test('no hardware id and no storage registered: the request is still signed '
      'and the next one does not hang', () async {
    if (di.isRegistered<LocalStorage>()) await di.unregister<LocalStorage>();
    final interceptor = HmacInterceptor();

    for (var i = 0; i < 2; i++) {
      final handler = _Handler();
      final options = RequestOptions(path: '/v1/cards');
      await interceptor
          .onRequest(options, handler)
          .timeout(const Duration(seconds: 5));

      expect(handler.rejected, isNull);
      expect(handler.passed?.headers['X-Device-ID'], isA<String>());
      expect(handler.passed?.headers['X-Signature'], isA<String>());
    }
  });
}
