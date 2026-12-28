/// JSON envelope shared by every response, matching what the client's
/// `ApiResponse.fromJson` expects (`{"data": ..., "error": {...}}`).
Map<String, dynamic> okBody(Object? data) => <String, dynamic>{
  'data': data,
  'error': null,
};

Map<String, dynamic> errorBody(String code, String message) =>
    <String, dynamic>{
      'data': null,
      'error': <String, dynamic>{'code': code, 'message': message},
    };

/// Error codes. The `auth.*` / `syst.*` values are the ones the client already
/// maps (`ApiCode`); the `wall.*` and `idem.*` codes are domain specific and
/// travel through `ApiCode.fromValue` as unknown-but-preserved codes.
abstract final class Codes {
  static const unauthorized = 'auth.401';
  static const biometricTokenRejected = 'auth.007';
  static const socialLoginRejected = 'auth.008';
  static const socialAccountExists = 'auth.009';
  static const wrongCode = 'auth.006';
  static const emailTaken = 'auth.010';
  static const tooManyRequests = 'auth.429';
  static const badRequest = 'syst.400';
  static const notFound = 'syst.404';
  static const unprocessable = 'syst.422';
  static const serverError = 'syst.500';
  static const unavailable = 'syst.503';
  static const upgradeRequired = 'syst.426';

  static const insufficientFunds = 'wall.001';
  static const accountFrozen = 'wall.002';
  static const currencyMismatch = 'wall.003';
  static const invalidAmount = 'wall.004';
  static const unknownAccount = 'wall.005';

  static const purchaseRejected = 'purc.001';
  static const purchasePending = 'purc.003';
  static const purchaseOfAnotherAccount = 'purc.004';

  static const idempotencyKeyReuse = 'idem.001';
  static const idempotencyInProgress = 'idem.002';

  static const badSignature = 'sign.001';
  static const badTimestamp = 'sign.002';
  static const unknownSigningKey = 'sign.003';
  static const replayedNonce = 'sign.004';
  static const sessionSignatureRequired = 'sign.005';
  static const signingKeyNotForSession = 'sign.006';
}

/// A failure that maps directly onto an HTTP response.
class ApiFailure implements Exception {
  ApiFailure(this.status, this.code, this.message);

  final int status;
  final String code;
  final String message;

  @override
  String toString() => 'ApiFailure($status, $code, $message)';
}
