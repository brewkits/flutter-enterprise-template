import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_base_core/services/biometric_vault.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:injectable/injectable.dart';
import 'package:local_auth/local_auth.dart';

@LazySingleton(as: IBiometricService)
class BiometricServiceImpl implements IBiometricService {
  BiometricServiceImpl(this._localStorage, this._vault);

  final LocalStorage _localStorage;
  final BiometricVault _vault;
  final _auth = LocalAuthentication();

  @override
  Future<bool> isAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      if (!canCheck && !isSupported) return false;

      final enrolledBiometrics = await _auth.getAvailableBiometrics();
      return enrolledBiometrics.isNotEmpty;
    } on Exception catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String localizedReason}) async {
    try {
      return await _auth.authenticate(
        localizedReason: localizedReason,
        persistAcrossBackgrounding: true,
        biometricOnly: true,
      );
    } on LocalAuthException catch (e) {
      // local_auth 3.x throws LocalAuthException/LocalAuthExceptionCode
      // instead of PlatformException with string codes. The enum is
      // explicitly documented as non-exhaustive ("clients should not
      // assume they can exhaustively match"), so this always needs a
      // fallback branch, not just the cases below.
      switch (e.code) {
        case LocalAuthExceptionCode.temporaryLockout:
        case LocalAuthExceptionCode.biometricLockout:
          throw const BiometricLockedOutException(
            'Biometric sensor is temporarily locked due to too many failed attempts. Please use your password.',
          );
        case LocalAuthExceptionCode.noBiometricsEnrolled:
          throw const BiometricEnrollmentChangedException(
            'Biometric enrollment changed or removed. For security, please login with your password again.',
          );
        default:
          return false;
      }
    } on Exception catch (_) {
      return false;
    }
  }

  @override
  Future<BiometricEnrollment?> enrollment() async => BiometricEnrollment.decode(
    await _localStorage.read<String>(StorageKey.biometricEnrollment),
  );

  @override
  Future<bool> hasToken() async => await enrollment() != null;

  @override
  Future<void> saveToken(
    String token, {
    required BiometricEnrollment enrollment,
    String? localizedReason,
  }) async {
    final reason = localizedReason ?? language.biometricAuthReason;
    // Whoever holds an unlocked phone must not be able to add themselves.
    if (!_vault.writePrompts && !await authenticate(localizedReason: reason)) {
      throw const BiometricCancelledException();
    }
    await _localStorage.delete(StorageKey.biometricEnrollment);
    await _vault.write(token, title: reason, cancelLabel: language.cancel);
    await _localStorage.write(StorageKey.biometricEnrollment, enrollment.encode());
  }

  @override
  Future<String?> loadToken({String? localizedReason}) async {
    if (!await hasToken()) return null;
    try {
      final token = await _vault.read(
        title: localizedReason ?? language.biometricAuthReason,
        cancelLabel: language.cancel,
      );
      if (token != null && token.isNotEmpty) return token;
    } on BiometricEnrollmentChangedException {
      await _forgetLostToken();
      rethrow;
    }
    // Stored once, unreadable now: the system dropped it with the biometrics
    // it was tied to.
    await _forgetLostToken();
    throw const BiometricEnrollmentChangedException(
      'The stored biometric login is gone; the enrolled biometrics changed.',
    );
  }

  /// The stored session goes first: it was locked behind this token, and with
  /// the token's record gone the next start of the app would open it without
  /// any check, for whoever added their own fingerprint.
  Future<void> _forgetLostToken() async {
    await _localStorage.clearSession();
    await clearToken();
  }

  @override
  Future<void> clearToken() async {
    await _localStorage.delete(StorageKey.biometricEnrollment);
    await _vault.delete();
  }
}
