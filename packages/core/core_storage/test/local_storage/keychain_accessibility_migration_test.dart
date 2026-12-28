import 'package:core_storage/local_storage/secure_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late _MockStorage storage;

  setUpAll(() {
    registerFallbackValue(IOSOptions.defaultOptions);
  });

  setUp(() {
    storage = _MockStorage();
    when(() => storage.containsKey(key: any(named: 'key'))).thenAnswer((_) async => false);
    when(storage.readAll).thenAnswer((_) async => {});
    when(() => storage.readAll(iOptions: any(named: 'iOptions', that: isNotNull)))
        .thenAnswer((_) async => {'access_token': 'a', 'db_key': 'k'});
    when(() => storage.delete(key: any(named: 'key'), iOptions: any(named: 'iOptions'))).thenAnswer((_) async {});
    when(() => storage.write(key: any(named: 'key'), value: any(named: 'value'))).thenAnswer((_) async {});
  });

  test('the database key and tokens stay readable while the phone is locked', () {
    expect(SecureStorage.keychainAccessibility, KeychainAccessibility.first_unlock_this_device);
  });

  test('items written with the old setting are rewritten once, values unchanged', () async {
    await SecureStorage.migrateKeychainAccessibility(storage);

    final readOptions = verify(() => storage.readAll(iOptions: captureAny(named: 'iOptions', that: isNotNull))).captured.single
        as IOSOptions;
    expect(readOptions.params['accessibility'], KeychainAccessibility.unlocked_this_device.name);
    verify(() => storage.delete(key: 'access_token', iOptions: any(named: 'iOptions'))).called(1);
    verify(() => storage.write(key: 'access_token', value: 'a')).called(1);
    verify(() => storage.write(key: 'db_key', value: 'k')).called(1);
    verify(() => storage.write(key: '__keychain_accessibility_v2', value: '1')).called(1);
  });

  test('killed after any step, the next start still finds every item', () async {
    // The keychain: one item per key, whatever its accessibility.
    late Map<String, (String value, bool migrated)> keychain;
    late int stepsLeft;
    void step() {
      if (stepsLeft-- == 0) throw Exception('killed');
    }

    final fake = _MockStorage();
    when(() => fake.containsKey(key: any(named: 'key')))
        .thenAnswer((i) async => keychain.containsKey(i.namedArguments[#key]));
    when(fake.readAll).thenAnswer(
      (_) async => {for (final e in keychain.entries) if (e.value.$2) e.key: e.value.$1},
    );
    when(() => fake.readAll(iOptions: any(named: 'iOptions', that: isNotNull))).thenAnswer(
      (_) async => {for (final e in keychain.entries) if (!e.value.$2) e.key: e.value.$1},
    );
    when(() => fake.delete(key: any(named: 'key'), iOptions: any(named: 'iOptions'))).thenAnswer((i) async {
      step();
      keychain.remove(i.namedArguments[#key]);
    });
    when(() => fake.write(key: any(named: 'key'), value: any(named: 'value'))).thenAnswer((i) async {
      step();
      final key = i.namedArguments[#key] as String;
      if (keychain[key]?.$2 == false) throw Exception('errSecDuplicateItem');
      keychain[key] = (i.namedArguments[#value] as String, true);
    });

    for (var kill = 0; kill < 12; kill++) {
      keychain = {'access_token': ('a', false), 'db_key': ('k', false)};
      stepsLeft = kill;
      await SecureStorage.migrateKeychainAccessibility(fake);
      stepsLeft = 1000;
      await SecureStorage.migrateKeychainAccessibility(fake);
      expect(keychain, {
        'access_token': ('a', true),
        'db_key': ('k', true),
        '__keychain_accessibility_v2': ('1', true),
      }, reason: 'killed at step $kill');
    }
  });

  test('runs only once', () async {
    when(() => storage.containsKey(key: '__keychain_accessibility_v2')).thenAnswer((_) async => true);

    await SecureStorage.migrateKeychainAccessibility(storage);

    verifyNever(() => storage.readAll(iOptions: any(named: 'iOptions')));
  });

  test('a locked keychain defers the migration without marking it done or throwing', () async {
    when(() => storage.readAll(iOptions: any(named: 'iOptions'))).thenThrow(Exception('errSecInteractionNotAllowed'));

    await expectLater(SecureStorage.migrateKeychainAccessibility(storage), completes);

    verifyNever(() => storage.write(key: '__keychain_accessibility_v2', value: any(named: 'value')));
  });
}
