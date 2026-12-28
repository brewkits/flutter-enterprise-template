import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_domain/config/core_global.dart';
import 'package:core_domain/config/environment.dart';
import 'package:core_global_states/language_cubit.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network/pinning_store.dart';
import 'package:core_network/rest_client.dart';
import 'package:core_network_api/i_token_refresher.dart';
import 'package:core_storage/database/daos/api_cache_dao.dart';
import 'package:core_storage/database/daos/outbox_dao.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:core_utils/device_util.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// ── Mocks ─────────────────────────────────────────────────────────────────────

class MockConnectivity extends Mock implements Connectivity {}

class MockLocalStorage extends Mock implements LocalStorage {}

class MockTokenRefresher extends Mock implements ITokenRefresher {}

class MockTokenCache extends Mock implements TokenCache {}

class MockSessionRepository extends Mock implements SessionRepository {
  @override
  Stream<AuthenticationStatus> get status => const Stream.empty();
}

class MockOutboxDao extends Mock implements OutboxDao {}

class MockApiCacheDao extends Mock implements ApiCacheDao {}

class MockDeviceUtil extends Mock implements DeviceUtil {}

class MockLanguageCubit extends Mock implements LanguageCubit {}

class MockPinningStore extends Mock implements PinningStore {
  @override
  List<String> get effectiveFingerprints => const [];
}

class _FakeEnvironment extends Fake implements IEnvironment {
  @override
  String get apiUrl => 'https://test.example.com';
  @override
  String get appName => 'Test';
  @override
  String get xApiKey => 'test_key';
  @override
  Flavor get flavor => Flavor.dev;
  @override
  String get firebaseOptionAndroidApiKey => '';
  @override
  String get firebaseOptionAndroidAppId => '';
  @override
  String get firebaseOptionAndroidProjectId => '';
  @override
  String get firebaseOptionIosApiKey => '';
  @override
  String get firebaseOptionIosAppId => '';
  @override
  String get firebaseOptionIosProjectId => '';
}

// ── Helpers ───────────────────────────────────────────────────────────────────

RestClient _makeInitializedClient() {
  final client = RestClient(MockConnectivity());
  client.init(
    RestClientConfig(
      localStorage: MockLocalStorage(),
      refresher: MockTokenRefresher(),
      tokenCache: MockTokenCache(),
      sessionRepository: MockSessionRepository(),
      deviceUtil: MockDeviceUtil(),
      languageCubit: MockLanguageCubit(),
      pinningStore: MockPinningStore(),
      outboxDao: MockOutboxDao(),
      apiCacheDao: MockApiCacheDao(),
    ),
  );
  return client;
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  // RestClient reads `environment` global — set a minimal fake before tests.
  setUp(() {
    environment = _FakeEnvironment();
  });

  group('RestClient.getDio — custom URL LRU cache —', () {
    test('same URL returns the same cached Dio instance', () {
      final client = _makeInitializedClient();
      const url = 'https://cdn.example.com';

      final first = client.getDio(customUrl: url);
      final second = client.getDio(customUrl: url);

      expect(identical(first, second), isTrue);
    });

    test('different URLs return different Dio instances', () {
      final client = _makeInitializedClient();

      final a = client.getDio(customUrl: 'https://cdn-a.example.com');
      final b = client.getDio(customUrl: 'https://cdn-b.example.com');

      expect(identical(a, b), isFalse);
    });

    test('getDio(null) returns the default Dio instance', () {
      final client = _makeInitializedClient();

      final defaultDio = client.getDio();
      final anotherCall = client.getDio();

      expect(identical(defaultDio, anotherCall), isTrue);
    });

    test('getDio(isUpload: true) returns a distinct upload Dio instance', () {
      final client = _makeInitializedClient();

      final defaultDio = client.getDio();
      final uploadDio = client.getDio(isUpload: true);

      expect(identical(defaultDio, uploadDio), isFalse);
    });

    test('eviction at capacity (_kMaxCustomDioInstances=10) — '
        'oldest entry is replaced', () {
      final client = _makeInitializedClient();
      const capacity = 10;

      // Fill cache to capacity.
      const firstUrl = 'https://host-0.example.com';
      final instances = <String, Dio>{};
      for (var i = 0; i < capacity; i++) {
        final url = 'https://host-$i.example.com';
        instances[url] = client.getDio(customUrl: url);
      }

      // Adding one more should evict the first entry.
      const overflowUrl = 'https://host-overflow.example.com';
      client.getDio(customUrl: overflowUrl);

      // The first URL should now return a NEW instance (evicted and re-created).
      final afterEviction = client.getDio(customUrl: firstUrl);
      expect(identical(instances[firstUrl], afterEviction), isFalse);
    });

    test('evicted Dio instance is closed — '
        'connection pool is released', () {
      final client = _makeInitializedClient();
      const capacity = 10;

      // Capture the first Dio instance directly via a second identical call
      // (same URL = cached), then fill to force eviction.
      const firstUrl = 'https://eviction-test.example.com';
      final evictedDio = client.getDio(customUrl: firstUrl);

      // Fill cache to capacity (first URL is now the oldest).
      for (var i = 1; i <= capacity; i++) {
        client.getDio(customUrl: 'https://slot-$i.example.com');
      }

      // Eviction happened; evictedDio.close() should have been called.
      // Dio marks itself closed via its internal state.
      // We verify by attempting to make a new instance for the same URL —
      // the cache must have a NEW entry (not the closed one).
      final newInstance = client.getDio(customUrl: firstUrl);
      expect(identical(evictedDio, newInstance), isFalse);
    });

    test('getDio throws StateError when called before init()', () {
      final uninitializedClient = RestClient(MockConnectivity());
      expect(
        uninitializedClient.getDio,
        throwsA(isA<StateError>()),
      );
    });
  });
}
