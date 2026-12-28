import 'package:core_domain/storage/storage_key.dart';
import 'package:core_network_api/base_remote_data_source.dart' show kOfflineCacheExtra;
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chaos/support/harness.dart';

void main() {
  late ChaosHarness h;

  setUp(() async => h = await ChaosHarness.start());
  tearDown(() async => h.dispose());

  test(
      'when the server rejects the refresh token, the session ends and the '
      'cached API responses of that account are removed', () async {
    await h.login();
    await h.dio.get<dynamic>(
      '/v1/wallet/accounts',
      options: Options(extra: {kOfflineCacheExtra: true}),
    );
    expect(await h.db.select(h.db.apiCacheEntries).get(), isNotEmpty);

    h.server.auth.epoch++; // every access token is now rejected
    await h.storage.write(StorageKey.userRefreshToken, 'rt_revoked');

    await expectLater(
      h.dio.get<dynamic>('/v1/cards'),
      throwsA(isA<DioException>()),
    );

    expect(h.tokenCache.accessToken, isNull);
    expect(await h.storage.read<String>(StorageKey.userAccessToken), isNull);
    expect(await h.db.select(h.db.apiCacheEntries).get(), isEmpty);
  });
}
