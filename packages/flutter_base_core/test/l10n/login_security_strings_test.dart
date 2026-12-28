import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/l10n/localizations_en.dart';
import 'package:flutter_base_core/l10n/localizations_ja.dart';
import 'package:flutter_base_core/l10n/localizations_vi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The login flow shows these strings via ApiCode -> localized lookup, so a
  // locale that silently returns an empty string would show a blank toast.
  final locales = <String, AppLocalizations>{
    'en': AppLocalizationsEn(),
    'ja': AppLocalizationsJa(),
    'vi': AppLocalizationsVi(),
  };

  group('login security / biometric strings —', () {
    for (final entry in locales.entries) {
      test('${entry.key}: all keys are non-empty', () {
        final l = entry.value;
        expect(l.integrityCheckFailed.trim(), isNotEmpty);
        expect(l.biometricNotSetUp.trim(), isNotEmpty);
        expect(l.biometricLoginLabel.trim(), isNotEmpty);
        expect(l.biometricAuthReason.trim(), isNotEmpty);
      });
    }

    test('ja and vi are translated, not English fallbacks', () {
      final en = locales['en']!;
      for (final code in ['ja', 'vi']) {
        final l = locales[code]!;
        expect(l.integrityCheckFailed, isNot(en.integrityCheckFailed));
        expect(l.biometricNotSetUp, isNot(en.biometricNotSetUp));
        expect(l.biometricLoginLabel, isNot(en.biometricLoginLabel));
        expect(l.biometricAuthReason, isNot(en.biometricAuthReason));
      }
    });
  });
}
