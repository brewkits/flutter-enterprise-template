import 'package:core_domain/storage/storage_key.dart';
import 'package:core_network/pinning_store.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Storage extends Mock implements LocalStorage {}

void main() {
  setUpAll(() => registerFallbackValue(StorageKey.pinnedFingerprints));

  test("an app's pins stay when an OTA list is applied, and are never removed by one", () async {
    final storage = _Storage();
    when(() => storage.write<String>(any(), any())).thenAnswer((_) async {});
    final store = PinningStore()..addBaseline(['aa11']);

    await store.updateFingerprints(['BB22'], storage, version: 2);
    expect(store.effectiveFingerprints, containsAll(['AA11', 'BB22']));

    await store.updateFingerprints(['CC33'], storage, version: 3);
    expect(store.effectiveFingerprints, containsAll(['AA11', 'CC33']));
    expect(store.effectiveFingerprints, isNot(contains('BB22')));
  });

  test('a baseline added after an OTA list keeps that list', () async {
    final storage = _Storage();
    when(() => storage.write<String>(any(), any())).thenAnswer((_) async {});
    final store = PinningStore();
    await store.updateFingerprints(['BB22'], storage, version: 2);

    store.addBaseline(['AA11']);
    expect(store.effectiveFingerprints, containsAll(['AA11', 'BB22']));
  });

  test('public-key pins keep their case; certificate pins are upper-cased', () {
    const keyPin = 'sha256/AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8=';
    final store = PinningStore()..addBaseline([' $keyPin ', 'ab' * 32]);
    expect(store.effectiveFingerprints, containsAll([keyPin, 'AB' * 32]));
  });
}
