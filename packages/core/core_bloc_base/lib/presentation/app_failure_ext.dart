import 'package:core_domain/core_domain.dart';
import 'package:core_error/error_message.dart';

extension AppFailureExt on AppFailure {
  /// Converts an [AppFailure] to an [ErrorMessage] for UI display.
  ///
  /// The code travels with it, so the page shows a translated message
  /// (`BasePageState.resolveLocalizedMessage`). Before, only the message was
  /// kept: a 404 became the English text 'Server error' and a session that
  /// ended showed the exception's toString().
  ErrorMessage toErrorMessage() => ErrorMessage(message: message, apiCode: code);
}
