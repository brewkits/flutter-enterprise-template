import 'package:equatable/equatable.dart';

/// A language the app can be shown in.
///
/// The base has three. An app adds its own with `AppExtensions.languages`.
class Language extends Equatable {
  const Language({required this.code, required this.name});

  static const japanese = Language(code: 'ja', name: '日本語');
  static const english = Language(code: 'en', name: 'English');
  static const vietnamese = Language(code: 'vi', name: 'Tiếng Việt');

  /// The languages the base has its own strings in.
  static const List<Language> values = [japanese, english, vietnamese];

  /// The languages of this app, in the order the picker shows them. Set once
  /// at the start, from `AppExtensions.languages`.
  static List<Language> supported = values;

  /// The ISO 639-1 code, also sent to the server as `X-Language`.
  final String code;

  /// What its own speakers call it, so that they can find it in the picker
  /// whatever language the app is in.
  final String name;

  /// The supported language with [code]; if there is none, English, or the
  /// app's first language when it has no English.
  static Language fromCode(String code) =>
      _find(code.toLowerCase()) ?? _find(english.code) ?? supported.first;

  static Language? _find(String code) => supported.where((l) => l.code == code).firstOrNull;

  @override
  List<Object?> get props => [code];

  @override
  String toString() => 'Language (code: $code)';
}
