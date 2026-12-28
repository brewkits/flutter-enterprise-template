import 'package:flutter/widgets.dart';

/// This app's own strings, in English and Vietnamese, added through
/// `AppExtensions.localizationsDelegates`. A real app would generate this
/// with `flutter gen-l10n`; it is written by hand to keep the example small.
class BlankStrings {
  BlankStrings(this.locale);

  final Locale locale;

  static const delegate = _BlankStringsDelegate();

  // ignore: prefer_constructors_over_static_methods, the Localizations.of pattern
  static BlankStrings of(BuildContext context) =>
      Localizations.of<BlankStrings>(context, BlankStrings) ?? BlankStrings(const Locale('en'));

  static const _values = {
    'en': {'welcomeTitle': 'Welcome to Blank App', 'welcomeBody': 'This page opens without signing in.', 'shortcutTitle': 'Catalogue'},
    'vi': {'welcomeTitle': 'Chào mừng đến Blank App', 'welcomeBody': 'Trang này mở được khi chưa đăng nhập.', 'shortcutTitle': 'Danh mục'},
  };

  String _get(String key) => (_values[locale.languageCode] ?? _values['en']!)[key]!;

  String get welcomeTitle => _get('welcomeTitle');
  String get welcomeBody => _get('welcomeBody');
  String get shortcutTitle => _get('shortcutTitle');
}

class _BlankStringsDelegate extends LocalizationsDelegate<BlankStrings> {
  const _BlankStringsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<BlankStrings> load(Locale locale) async => BlankStrings(locale);

  @override
  bool shouldReload(_BlankStringsDelegate old) => false;
}
