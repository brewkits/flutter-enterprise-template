import 'package:core_domain/storage/storage_key.dart';
import 'package:core_global_states/consent_cubit.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStorage extends LocalStorage {
  final values = <StorageKey, Object?>{};
  bool failReads = false;

  @override
  Future<LocalStorage> init() async => this;
  @override
  Future<void> write<T>(StorageKey key, T value) async => values[key] = value;
  @override
  Future<T?> read<T>(StorageKey key) async {
    if (failReads) throw Exception('keychain locked');
    return values[key] as T?;
  }

  @override
  Future<void> delete(StorageKey key) async => values.remove(key);
  @override
  Future<void> clearAll() async => values.clear();
}

void main() {
  group('TelemetryConsent', () {
    test('encode and decode round-trip', () {
      const consent = TelemetryConsent({
        ConsentPurpose.analytics: ConsentChoice.denied,
        ConsentPurpose.crashReports: ConsentChoice.granted,
      });
      expect(TelemetryConsent.decode(consent.encode()), consent);
      expect(consent.allows(ConsentPurpose.crashReports), isTrue);
      expect(consent.allows(ConsentPurpose.analytics), isFalse);
    });

    test('a damaged value counts as no answer, never as granted', () {
      final consent = TelemetryConsent.decode('analytics=yes;crashReports;x=granted');
      expect(consent.choiceFor(ConsentPurpose.analytics), ConsentChoice.unknown);
      expect(consent.needsAnswerFor(ConsentPurpose.values), isTrue);
    });
  });

  group('ConsentCubit', () {
    late _MemoryStorage storage;
    late ConsentCubit cubit;

    setUp(() {
      storage = _MemoryStorage();
      cubit = ConsentCubit(storage);
    });

    tearDown(() => cubit.close());

    test('asks when the app sends something and nothing was answered', () async {
      cubit.configure(purposes: {ConsentPurpose.crashReports}, mode: ConsentMode.askFirst);
      expect(cubit.needsAnswer, isFalse, reason: 'not loaded yet');
      await cubit.load();
      expect(cubit.needsAnswer, isTrue);
      expect(cubit.state.allows(ConsentPurpose.crashReports), isFalse);
    });

    test('does not ask when the app sends nothing', () async {
      cubit.configure(purposes: const {}, mode: ConsentMode.askFirst);
      await cubit.load();
      expect(cubit.needsAnswer, isFalse);
      expect(cubit.userCanChoose, isFalse);
    });

    test('notRequired grants everything without asking', () async {
      cubit.configure(purposes: ConsentPurpose.values.toSet(), mode: ConsentMode.notRequired);
      await cubit.load();
      expect(cubit.needsAnswer, isFalse);
      expect(cubit.userCanChoose, isFalse);
      expect(cubit.state, TelemetryConsent.allGranted);
    });

    test('keeps the answers and reads them on the next start', () async {
      cubit.configure(purposes: ConsentPurpose.values.toSet(), mode: ConsentMode.askFirst);
      await cubit.load();
      await cubit.choose({ConsentPurpose.analytics: false, ConsentPurpose.crashReports: true});

      final next = ConsentCubit(storage)
        ..configure(purposes: ConsentPurpose.values.toSet(), mode: ConsentMode.askFirst);
      await next.load();
      expect(next.needsAnswer, isFalse);
      expect(next.state.allows(ConsentPurpose.crashReports), isTrue);
      expect(next.state.allows(ConsentPurpose.analytics), isFalse);
      await next.close();
    });

    test('chooseAll answers every purpose the app uses', () async {
      cubit.configure(purposes: ConsentPurpose.values.toSet(), mode: ConsentMode.askFirst);
      await cubit.load();
      await cubit.chooseAll(granted: false);
      expect(cubit.needsAnswer, isFalse);
      expect(cubit.state.choiceFor(ConsentPurpose.analytics), ConsentChoice.denied);
    });

    test('a failed read asks again instead of assuming consent', () async {
      storage
        ..values[StorageKey.telemetryConsent] = TelemetryConsent.allGranted.encode()
        ..failReads = true;
      cubit.configure(purposes: ConsentPurpose.values.toSet(), mode: ConsentMode.askFirst);
      await cubit.load();
      expect(cubit.needsAnswer, isTrue);
    });
  });
}
