import 'package:core_domain/config/core_global.dart';
import 'package:core_domain/config/environment.dart';
import 'package:core_network/ota/module_registry_service.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRestClient extends Mock implements IRestClient {}

class MockDio extends Mock implements Dio {}

class _Environment extends Fake implements IEnvironment {
  _Environment(this.flavor);

  @override
  final Flavor flavor;
}

Response<dynamic> _makeResponse({dynamic data}) {
  return Response(data: data, requestOptions: RequestOptions(path: '/test'));
}

void main() {
  late MockRestClient mockRestClient;
  late MockDio mockDio;
  late ModuleRegistryServiceImpl service;

  setUp(() {
    environment = _Environment(Flavor.staging);
    mockDio = MockDio();
    mockRestClient = MockRestClient();
    when(() => mockRestClient.getDio()).thenReturn(mockDio);
    when(
      () => mockRestClient.getDio(customUrl: any(named: 'customUrl')),
    ).thenReturn(mockDio);
    service = ModuleRegistryServiceImpl(mockRestClient);
  });

  group('ModuleRegistryServiceImpl.getModuleInfo —', () {
    test(
      'returns null without ever calling the network when OTA_MANIFEST_URL '
      'is unset (the compile-time default in any test binary)',
      () async {
        final result = await service.getModuleInfo('promo_banner');

        expect(result, isNull);
        verifyNever(
          () => mockDio.get<dynamic>(any(), options: any(named: 'options')),
        );
      },
    );
  });

  group('the manifest', () {
    const url = 'https://cdn.test/manifest.json';
    const good = '{"name":"promo","version":"1","sdui_url":"https://cdn.test/p.json","checksum":"c"}';
    void answer(dynamic data) => when(
      () => mockDio.get<dynamic>(url, options: any(named: 'options')),
    ).thenAnswer((_) async => _makeResponse(data: data));

    setUp(() => service = ModuleRegistryServiceImpl(mockRestClient, manifestUrl: url));

    test('is read once and names the modules; a bad entry is skipped', () async {
      answer('[{"name":5}, 7, $good]');
      expect((await service.getModuleInfo('promo'))?.version, '1');
      expect(await service.getModuleInfo('other'), isNull);
      verify(() => mockDio.get<dynamic>(url, options: any(named: 'options'))).called(1);
    });

    test('that is empty, broken or unreachable gives no module', () async {
      for (final data in <dynamic>[null, '', '{', '{}', 5]) {
        answer(data);
        service = ModuleRegistryServiceImpl(mockRestClient, manifestUrl: url);
        expect(await service.getModuleInfo('promo'), isNull, reason: '$data');
      }
      when(() => mockDio.get<dynamic>(url, options: any(named: 'options'))).thenThrow(Exception('offline'));
      service = ModuleRegistryServiceImpl(mockRestClient, manifestUrl: url);
      expect(await service.getModuleInfo('promo'), isNull);
    });
  });

  group('ModuleRegistryServiceImpl.fetchModuleContent —', () {
    const metadata = ModuleMetadata(
      name: 'promo_banner',
      version: '1.2',
      sduiUrl: 'https://example.com/modules/promo_banner.json',
      checksum: 'sha256:373e49bf6e5eafad3017a6bcda39dec473a2d8d07dd3cb186854e6464eaa8b63',
    );

    test('parses a JSON-string response body (real server shape)', () async {
      when(
        () => mockDio.get<dynamic>(metadata.sduiUrl, options: any(named: 'options')),
      ).thenAnswer(
        (_) async => _makeResponse(data: '{"type":"banner","image_url":"x"}'),
      );

      final result = await service.fetchModuleContent(metadata);

      expect(result, {'type': 'banner', 'image_url': 'x'});
    });

    test(
      'accepts an already-decoded Map response body (mock interceptor shape)',
      () async {
        service = ModuleRegistryServiceImpl(mockRestClient, acceptDecodedBodies: true);
        when(
          () => mockDio.get<dynamic>(metadata.sduiUrl, options: any(named: 'options')),
        ).thenAnswer(
          (_) async => _makeResponse(data: {'type': 'banner', 'image_url': 'x'}),
        );

        final result = await service.fetchModuleContent(metadata);

        expect(result, {'type': 'banner', 'image_url': 'x'});
      },
    );

    test(
      'refuses a decoded Map body outside the mock flavors: its checksum '
      'cannot be checked',
      () async {
        service = ModuleRegistryServiceImpl(mockRestClient, acceptDecodedBodies: false);
        when(
          () => mockDio.get<dynamic>(metadata.sduiUrl, options: any(named: 'options')),
        ).thenAnswer(
          (_) async => _makeResponse(data: {'type': 'banner', 'image_url': 'tampered'}),
        );

        final result = await service.fetchModuleContent(metadata);

        expect(result, isNull);
      },
    );

    group('an unsigned module is refused, before it is fetched,', () {
      Future<void> expectRefused(ModuleRegistryServiceImpl service) async {
        expect(await service.fetchModuleContent(metadata), isNull);
        verifyNever(() => mockDio.get<dynamic>(any(), options: any(named: 'options')));
      }

      test('in production, when no key is configured', () async {
        environment = _Environment(Flavor.production);
        await expectRefused(service);
      });

      test('in every flavor, when a key is configured', () async {
        await expectRefused(ModuleRegistryServiceImpl(mockRestClient, publicKeyPem: 'AAAA'));
      });
    });

    test('returns null when the response data is null', () async {
      when(
        () => mockDio.get<dynamic>(metadata.sduiUrl, options: any(named: 'options')),
      ).thenAnswer((_) async => _makeResponse());

      final result = await service.fetchModuleContent(metadata);

      expect(result, isNull);
    });

    test('returns null when the JSON string does not decode to a Map', () async {
      when(
        () => mockDio.get<dynamic>(metadata.sduiUrl, options: any(named: 'options')),
      ).thenAnswer((_) async => _makeResponse(data: '[1, 2, 3]'));

      final result = await service.fetchModuleContent(metadata);

      expect(result, isNull);
    });

    test('returns null and does not throw when the request fails', () async {
      when(() => mockDio.get<dynamic>(metadata.sduiUrl, options: any(named: 'options'))).thenThrow(
        DioException(requestOptions: RequestOptions(path: metadata.sduiUrl)),
      );

      final result = await service.fetchModuleContent(metadata);

      expect(result, isNull);
    });

    test('caches the fetched content for getCachedContent', () async {
      when(
        () => mockDio.get<dynamic>(metadata.sduiUrl, options: any(named: 'options')),
      ).thenAnswer(
        (_) async => _makeResponse(data: '{"type":"banner","image_url":"x"}'),
      );

      expect(service.getCachedContent(metadata.name), isNull);

      await service.fetchModuleContent(metadata);

      expect(service.getCachedContent(metadata.name), {
        'type': 'banner',
        'image_url': 'x',
      });
    });
  });

  group('ModuleRegistryServiceImpl.getCachedContent —', () {
    test('returns null for a module that was never fetched', () {
      expect(service.getCachedContent('never_fetched'), isNull);
    });
  });

  group('ModuleRegistryServiceImpl checksum —', () {
    const body = '{"type":"banner","image_url":"x"}';

    ModuleMetadata meta(String checksum) => ModuleMetadata(
      name: 'promo_banner',
      version: '1.2',
      sduiUrl: 'https://cdn.example.com/modules/promo_banner.json',
      checksum: checksum,
    );

    test('fetches from the module host, not through the API client', () async {
      when(
        () => mockDio.get<dynamic>(any(), options: any(named: 'options')),
      ).thenAnswer((_) async => _makeResponse(data: body));

      await service.fetchModuleContent(meta('373e49bf6e5eafad3017a6bcda39dec473a2d8d07dd3cb186854e6464eaa8b63'));

      verify(
        () => mockRestClient.getDio(customUrl: 'https://cdn.example.com'),
      ).called(1);
      verifyNever(() => mockRestClient.getDio());
    });

    test('rejects a body that does not match its checksum', () async {
      when(
        () => mockDio.get<dynamic>(any(), options: any(named: 'options')),
      ).thenAnswer(
        (_) async => _makeResponse(data: '{"type":"banner","image_url":"evil"}'),
      );

      expect(await service.fetchModuleContent(meta('373e49bf6e5eafad3017a6bcda39dec473a2d8d07dd3cb186854e6464eaa8b63')), isNull);
      expect(service.getCachedContent('promo_banner'), isNull);
    });

    test('rejects content whose manifest entry has no checksum', () async {
      when(
        () => mockDio.get<dynamic>(any(), options: any(named: 'options')),
      ).thenAnswer((_) async => _makeResponse(data: body));

      expect(await service.fetchModuleContent(meta('')), isNull);
    });

    test('checksumMatches accepts plain hex and the sha256: prefix', () {
      expect(ModuleRegistryServiceImpl.checksumMatches(body, '373e49bf6e5eafad3017a6bcda39dec473a2d8d07dd3cb186854e6464eaa8b63'), isTrue);
      expect(
        ModuleRegistryServiceImpl.checksumMatches(body, 'SHA256:${'373e49bf6e5eafad3017a6bcda39dec473a2d8d07dd3cb186854e6464eaa8b63'.toUpperCase()}'),
        isTrue,
      );
      expect(ModuleRegistryServiceImpl.checksumMatches(body, ''), isFalse);
    });
  });
}
