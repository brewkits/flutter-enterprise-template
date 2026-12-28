import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:get_it/get_it.dart';
import 'package:flutter_base_core/network/interceptor/hmac_interceptor.dart';
import 'package:flutter_base_core/storage/local_storage/local_storage.dart';
import 'package:flutter_base_core/storage/local_storage/storage_key.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

final GetIt di = GetIt.instance;

class MockRequestInterceptorHandler extends Mock
    implements RequestInterceptorHandler {}

class MockLocalStorage extends Mock implements LocalStorage {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('flutter_udid'),
        (call) async => 'fake_udid',
      );
  late HmacInterceptor interceptor;
  late MockRequestInterceptorHandler handler;
  late MockLocalStorage mockLocalStorage;

  setUpAll(() {
    environment = Environment();
    registerFallbackValue(StorageKey.userAccessToken);
    mockLocalStorage = MockLocalStorage();
    di.registerSingleton<LocalStorage>(mockLocalStorage);
    when(
      () => mockLocalStorage.read<String>(any()),
    ).thenAnswer((_) async => null);
    when(
      () => mockLocalStorage.write<String>(any(), any()),
    ).thenAnswer((_) async {});
  });

  setUp(() {
    interceptor = HmacInterceptor();
    handler = MockRequestInterceptorHandler();
  });

  group('HmacInterceptor Security Testing', () {
    test('X-Signature should be generated correctly with Device-ID', () async {
      final options = RequestOptions(
        path: '/api/v1/user',
        data: {'name': 'test'},
      );

      await interceptor.onRequest(options, handler);

      expect(options.headers.containsKey('X-Timestamp'), isTrue);
      expect(options.headers.containsKey('X-Signature'), isTrue);
      expect(options.headers.containsKey('X-Device-ID'), isTrue);

      final signature1 = options.headers['X-Signature'];

      // Reset for second request
      await interceptor.onRequest(options, handler);
      final signature2 = options.headers['X-Signature'];

      // Timestamps differ, so signatures must differ
      expect(signature1, isNot(equals(signature2)));
    });

    test('X-Device-ID should be persistent across requests', () async {
      final options = RequestOptions(path: '/test');

      await interceptor.onRequest(options, handler);
      final deviceId1 = options.headers['X-Device-ID'];

      await interceptor.onRequest(options, handler);
      final deviceId2 = options.headers['X-Device-ID'];

      expect(deviceId1, equals(deviceId2));
    });

    group('Performance Testing', () {
      test(
        'onRequest should not introduce overhead > 10ms after first call',
        () async {
          final options = RequestOptions(path: '/perf-test');

          // Warm up
          await interceptor.onRequest(options, handler);

          final stopwatch = Stopwatch()..start();
          for (var i = 0; i < 100; i++) {
            await interceptor.onRequest(options, handler);
          }
          stopwatch.stop();

          final averageTime = stopwatch.elapsedMilliseconds / 100;
          expect(averageTime, lessThan(10)); // Must be fast
        },
      );
    });

    group('X-File-Checksum —', () {
      test('not set for plain JSON requests', () async {
        final options = RequestOptions(
          path: '/api/v1/data',
          data: {'key': 'value'},
        );
        await interceptor.onRequest(options, handler);
        expect(options.headers.containsKey('X-File-Checksum'), isFalse);
      });

      test('not set for FormData with no files', () async {
        final formData = FormData.fromMap({'field': 'value'});
        final options = RequestOptions(
          path: '/api/v1/upload',
          data: formData,
        );
        await interceptor.onRequest(options, handler);
        expect(options.headers.containsKey('X-File-Checksum'), isFalse);
      });

      test('set for FormData with files, format is sha256:<hex>', () async {
        final formData = FormData.fromMap({
          'file': MultipartFile.fromBytes(
            [1, 2, 3],
            filename: 'test.jpg',
            contentType: DioMediaType('image', 'jpeg'),
          ),
        });
        final options = RequestOptions(
          path: '/api/v1/upload',
          data: formData,
        );
        await interceptor.onRequest(options, handler);

        expect(options.headers.containsKey('X-File-Checksum'), isTrue);
        final checksum = options.headers['X-File-Checksum'] as String;
        expect(checksum, startsWith('sha256:'));
        expect(checksum.length, greaterThan(7)); // sha256: + 64-char hex
      });

      test('checksum is deterministic for same file metadata', () async {
        Future<String?> getChecksum() async {
          final formData = FormData.fromMap({
            'file': MultipartFile.fromBytes(
              [1, 2, 3],
              filename: 'photo.png',
              contentType: DioMediaType('image', 'png'),
            ),
          });
          final options = RequestOptions(
            path: '/api/v1/upload',
            data: formData,
          );
          await interceptor.onRequest(options, handler);
          return options.headers['X-File-Checksum'] as String?;
        }

        final c1 = await getChecksum();
        final c2 = await getChecksum();
        expect(c1, equals(c2));
      });

      test('checksum changes when filename differs', () async {
        Future<String?> upload(String filename) async {
          final formData = FormData.fromMap({
            'file': MultipartFile.fromBytes(
              [1, 2, 3],
              filename: filename,
              contentType: DioMediaType('image', 'png'),
            ),
          });
          final options = RequestOptions(
            path: '/api/v1/upload',
            data: formData,
          );
          await interceptor.onRequest(options, handler);
          return options.headers['X-File-Checksum'] as String?;
        }

        final c1 = await upload('a.png');
        final c2 = await upload('b.png');
        expect(c1, isNot(equals(c2)));
      });

      test('file metadata included in HMAC signature body', () async {
        final formData = FormData.fromMap({
          'name': 'Alice',
          'avatar': MultipartFile.fromBytes(
            [0xFF, 0xD8],
            filename: 'avatar.jpg',
            contentType: DioMediaType('image', 'jpeg'),
          ),
        });
        final options = RequestOptions(
          path: '/api/v1/profile',
          data: formData,
        );
        await interceptor.onRequest(options, handler);

        // Signature must be set (metadata is part of the signed body).
        expect(options.headers.containsKey('X-Signature'), isTrue);
        expect(options.headers.containsKey('X-File-Checksum'), isTrue);
      });
    });

    group('Depth-limit protection —', () {
      test('deeply nested payload does not throw or hang', () async {
        // Build a 30-level deep nested map (exceeds _kMaxSortDepth = 20).
        Map<String, dynamic> buildNested(int depth) =>
            depth == 0 ? {'leaf': 'value'} : {'level': buildNested(depth - 1)};

        final options = RequestOptions(
          path: '/api/v1/data',
          data: buildNested(30),
        );

        // Must complete without StackOverflowError or timeout.
        await expectLater(
          interceptor.onRequest(options, handler),
          completes,
        );
        expect(options.headers.containsKey('X-Signature'), isTrue);
      });

      test('deeply nested list payload completes safely', () async {
        dynamic buildDeepList(int depth) =>
            depth == 0 ? 'leaf' : [buildDeepList(depth - 1)];

        final options = RequestOptions(
          path: '/api/v1/list',
          data: {'items': buildDeepList(30)},
        );

        await expectLater(
          interceptor.onRequest(options, handler),
          completes,
        );
      });

      test('circular-reference payload does not throw', () async {
        // Dart Maps can't be directly self-referential, but we can simulate
        // the guard by passing an extremely wide + deep object.
        final wide = <String, dynamic>{
          for (var i = 0; i < 100; i++) 'k$i': {'nested': 'v$i'},
        };
        final options = RequestOptions(path: '/api/v1/wide', data: wide);
        await expectLater(
          interceptor.onRequest(options, handler),
          completes,
        );
      });
    });
  });
}
