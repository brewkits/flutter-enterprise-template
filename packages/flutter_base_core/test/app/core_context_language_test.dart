import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_test/flutter_test.dart';

/// `language` is documented as safe anywhere; cubits now use it for
/// user-facing text (L3). Without a widgets binding (plain unit tests, a
/// background isolate) it used to throw instead of falling back.
void main() {
  test('language falls back to the default locale without a binding', () {
    expect(languageOrNull, isNull);
    expect(language.pushNotificationsUnavailable, isNotEmpty);
    expect(language.loading, 'Loading');
  });
}
