import 'dart:convert';

import 'package:core_domain/storage/storage_key.dart';
import 'package:core_network/pinning_store.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:core_utils/asymmetric_verifier.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Storage extends Mock implements LocalStorage {}

/// Accepts exactly one signed string, like a real key would.
class _Verifier extends Fake implements AsymmetricSignatureVerifier {
  _Verifier(this.signedContent);
  final String signedContent;
  @override
  bool verify(String dataString, String signatureBase64) =>
      signatureBase64 == 'good' && dataString == signedContent;
}

String _payload({
  required int version,
  String expiresAt = '2030-01-01T00:00:00Z',
  List<String> pins = const ['AA'],
  String signature = 'good',
}) => jsonEncode({
  'fingerprints': pins,
  'version': version,
  'expires_at': expiresAt,
  'signature': signature,
});

_Verifier _signerFor(int version, {String expiresAt = '2030-01-01T00:00:00Z', List<String> pins = const ['AA']}) =>
    _Verifier(
      PinningStore.canonicalPinPayload(
        fingerprints: pins,
        version: version,
        expiresAt: expiresAt,
      ),
    );

void main() {
  late _Storage storage;
  late PinningStore store;
  final now = DateTime.utc(2027);

  setUpAll(() => registerFallbackValue(StorageKey.pinnedFingerprints));

  setUp(() {
    storage = _Storage();
    when(() => storage.write<String>(any(), any())).thenAnswer((_) async {});
    store = PinningStore();
  });

  test('the canonical string has a fixed key order', () {
    expect(
      PinningStore.canonicalPinPayload(
        fingerprints: ['AA'],
        version: 3,
        expiresAt: '2030-01-01T00:00:00Z',
      ),
      '{"expires_at":"2030-01-01T00:00:00Z","fingerprints":["AA"],"version":3}',
    );
  });

  test('applies a valid, newer, unexpired list', () async {
    final ok = await store.updateFingerprintsWithSignature(
      _payload(version: 2), storage, _signerFor(2), now: now,
    );
    expect(ok, isTrue);
    expect(store.effectiveFingerprints, contains('AA'));
  });

  test('refuses a bad signature', () async {
    final ok = await store.updateFingerprintsWithSignature(
      _payload(version: 2, signature: 'bad'), storage, _signerFor(2), now: now,
    );
    expect(ok, isFalse);
  });

  test('refuses an expired list', () async {
    const past = '2026-01-01T00:00:00Z';
    final ok = await store.updateFingerprintsWithSignature(
      _payload(version: 2, expiresAt: past), storage,
      _signerFor(2, expiresAt: past), now: now,
    );
    expect(ok, isFalse);
  });

  test('refuses a replay of an older or equal version', () async {
    await store.updateFingerprintsWithSignature(
      _payload(version: 5), storage, _signerFor(5), now: now,
    );
    final replay = await store.updateFingerprintsWithSignature(
      _payload(version: 4, pins: const ['OLD']), storage,
      _signerFor(4, pins: const ['OLD']), now: now,
    );
    expect(replay, isFalse);
    expect(store.effectiveFingerprints, isNot(contains('OLD')));
  });

  test('the version survives a restart', () async {
    when(() => storage.read<String>(StorageKey.pinnedFingerprints)).thenAnswer(
      (_) async => jsonEncode({'version': 5, 'fingerprints': ['AA']}),
    );
    await store.loadFromStorage(storage);
    final replay = await store.updateFingerprintsWithSignature(
      _payload(version: 5), storage, _signerFor(5), now: now,
    );
    expect(replay, isFalse);
  });

  test('an unversioned list saved by an older build still loads', () async {
    when(() => storage.read<String>(StorageKey.pinnedFingerprints))
        .thenAnswer((_) async => jsonEncode(['LEGACY']));
    await store.loadFromStorage(storage);
    expect(store.effectiveFingerprints, contains('LEGACY'));
  });

  group('a saved list is not trusted past its expiry —', () {
    const expiresAt = '2028-01-01T00:00:00Z';

    Future<String> saveSignedList() async {
      final ok = await store.updateFingerprintsWithSignature(
        _payload(version: 2, expiresAt: expiresAt, pins: const ['OTA']),
        storage,
        _signerFor(2, expiresAt: expiresAt, pins: const ['OTA']),
        now: now,
      );
      expect(ok, isTrue);
      return verify(
        () => storage.write<String>(StorageKey.pinnedFingerprints, captureAny()),
      ).captured.single as String;
    }

    test('loaded before its expiry, it applies', () async {
      final saved = await saveSignedList();
      when(() => storage.read<String>(StorageKey.pinnedFingerprints)).thenAnswer((_) async => saved);

      final restarted = PinningStore();
      await restarted.loadFromStorage(storage, now: DateTime.utc(2027, 6));

      expect(restarted.effectiveFingerprints, contains('OTA'));
    });

    test('loaded after its expiry, it is ignored but still blocks a replay', () async {
      final saved = await saveSignedList();
      when(() => storage.read<String>(StorageKey.pinnedFingerprints)).thenAnswer((_) async => saved);

      final restarted = PinningStore();
      await restarted.loadFromStorage(storage, now: DateTime.utc(2028, 6));

      expect(restarted.effectiveFingerprints, isNot(contains('OTA')));
      final replay = await restarted.updateFingerprintsWithSignature(
        _payload(version: 2, pins: const ['OTA']), storage, _signerFor(2, pins: const ['OTA']),
        now: DateTime.utc(2028, 6),
      );
      expect(replay, isFalse);
    });
  });
}
