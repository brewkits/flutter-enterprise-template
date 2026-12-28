import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_error/error_message.dart';
import 'package:flutter_base_core/error/error_text.dart';
import 'package:flutter_base_core/l10n/localizations_en.dart';
import 'package:flutter_base_core/l10n/localizations_vi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final en = AppLocalizationsEn();
  final vi = AppLocalizationsVi();

  test('a known code wins over any message', () {
    const e = ErrorMessage(message: 'DioException [bad response] ...', apiCode: ApiCode.notFound);
    expect(errorTextFor(e, en), en.notFound);
    expect(errorTextFor(e, vi), vi.notFound);
  });

  test("an unknown code shows the server's own message", () {
    final e = ErrorMessage(message: 'Hết hàng', apiCode: ApiCode.fromValue('shop.001'));
    expect(errorTextFor(e, vi), 'Hết hàng');
  });

  test('nothing to go on: the generic line, never an empty toast', () {
    expect(errorTextFor(const ErrorMessage(message: ''), en), en.apiUnknowErrorMessage);
  });

  test('every code the app defines has its own line', () {
    for (final code in [
      ApiCode.badRequest,
      ApiCode.unauthorized,
      ApiCode.forbidden,
      ApiCode.notFound,
      ApiCode.conflict,
      ApiCode.unprocessableEntity,
      ApiCode.tooManyRequests,
      ApiCode.internalError,
      ApiCode.serviceUnavailable,
      ApiCode.networkError,
      ApiCode.queuedOffline,
      ApiCode.sslPinningFailed,
      ApiCode.sessionExpired,
      ApiCode.userNotExisted,
      ApiCode.invalidParameters,
    ]) {
      expect(textForCode(code, vi), isNotNull, reason: code.code);
    }
  });

  test('every HTTP error status maps to a code with words', () {
    for (final status in [400, 401, 403, 404, 409, 422, 429, 500, 502, 503, 504]) {
      final code = ApiCode.forHttpStatus(status)!;
      expect(textForCode(code, en), isNotNull, reason: '$status');
    }
  });
}
