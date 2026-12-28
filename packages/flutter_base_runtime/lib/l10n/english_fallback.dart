import 'package:flutter/widgets.dart';

/// [delegate], in English for a language it has no strings for.
///
/// Without it a screen of the base would fail in a language that only the app
/// has. The app's own delegates come first, so strings it brings for a base
/// class in that language are used instead.
class EnglishFallback<T> extends LocalizationsDelegate<T> {
  const EnglishFallback(this.delegate);

  final LocalizationsDelegate<T> delegate;

  @override
  Type get type => delegate.type;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<T> load(Locale locale) =>
      delegate.load(delegate.isSupported(locale) ? locale : const Locale('en'));

  @override
  bool shouldReload(EnglishFallback<T> old) => delegate.shouldReload(old.delegate);
}
