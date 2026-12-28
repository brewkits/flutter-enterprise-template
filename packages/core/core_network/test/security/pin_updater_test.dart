import 'package:core_network/pin_updater_service.dart';
import 'package:core_network/pinning_store.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:core_utils/asymmetric_verifier.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockDio extends Mock implements Dio {}
class MockPinningStore extends Mock implements PinningStore {}
class MockLocalStorage extends Mock implements LocalStorage {}
class MockAsymmetricSignatureVerifier extends Mock implements AsymmetricSignatureVerifier {}

void main() {
  setUpAll(() {
    registerFallbackValue(MockLocalStorage());
    registerFallbackValue(MockAsymmetricSignatureVerifier());
  });

  group('PinUpdaterService - Security Tests', () {
    late MockPinningStore mockPinningStore;
    late MockLocalStorage mockLocalStorage;
    late PinUpdaterService pinUpdaterService;

    setUp(() {
      mockPinningStore = MockPinningStore();
      mockLocalStorage = MockLocalStorage();
      pinUpdaterService = PinUpdaterService.test(mockPinningStore, mockLocalStorage);
    });

    test('verifyAndApplyOtaPayload - delegates verification to PinningStore and returns result', () async {
      const payload = '{"fingerprints":["sha256/A1B2C3"],"signature":"xyz"}';
      
      when(
        () => mockPinningStore.updateFingerprintsWithSignature(
          any(),
          any(),
          any(),
        ),
      ).thenAnswer((_) async => true);

      final result = await pinUpdaterService.verifyAndApplyOtaPayload(payload);

      expect(result, isTrue);
      verify(
        () => mockPinningStore.updateFingerprintsWithSignature(
          payload,
          mockLocalStorage,
          any(),
        ),
      ).called(1);
    });

    test('verifyAndApplyOtaPayload - returns false when PinningStore throws Exception', () async {
      const payload = '{"fingerprints":["sha256/A1B2C3"],"signature":"invalid"}';

      when(
        () => mockPinningStore.updateFingerprintsWithSignature(
          any(),
          any(),
          any(),
        ),
      ).thenThrow(Exception('Verification failed'));

      final result = await pinUpdaterService.verifyAndApplyOtaPayload(payload);

      expect(result, isFalse);
    });

    test(
      'with the placeholder public key it constructs, and neither fetches nor '
      'applies remote pins',
      () async {
        final dio = MockDio();
        final service = PinUpdaterService(mockPinningStore, mockLocalStorage);

        final applied = await service.verifyAndApplyOtaPayload(
          '{"fingerprints":["sha256/A1B2C3"],"signature":"xyz"}',
        );
        await service.refreshPins(dio, 'https://cdn.test/pins.json');

        expect(applied, isFalse);
        verifyZeroInteractions(dio);
        verifyZeroInteractions(mockPinningStore);
      },
    );
  });
}
