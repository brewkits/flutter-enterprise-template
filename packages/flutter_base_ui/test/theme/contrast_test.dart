import 'package:flutter/material.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/theme/dark_theme.dart';
import 'package:flutter_base_ui/theme/light_theme.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG 2.1 contrast ratio between two opaque colours.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

const double _aaNormalText = 4.5;

void main() {
  final themes = <String, AppThemeData>{
    'light': LightTheme.self(),
    'dark': DarkTheme.self(),
  };

  test('contrastRatio matches the WCAG reference values', () {
    expect(contrastRatio(Colors.black, Colors.white), closeTo(21, 0.01));
    expect(contrastRatio(Colors.white, Colors.white), closeTo(1, 0.01));
  });

  // Every pair the components draw text with. A palette change that makes one
  // of them unreadable fails here.
  for (final MapEntry(key: name, value: t) in themes.entries) {
    group('$name theme meets WCAG AA (4.5:1) for', () {
      final page = t.pageBackgroundColor;
      final card = t.cardColor;
      final primary = t.backgroundPrimaryBackgroundColor;
      final pairs = <String, (Color, Color)>{
        for (final (where, surface) in [('page', page), ('card', card), ('primary background', primary)]) ...{
          'primary text on $where': (t.textPrimaryTextColor, surface),
          'secondary text on $where': (t.textSecondaryTextColor, surface),
          'tertiary text on $where': (t.textTertiaryColor, surface),
          'brand colour on $where': (t.primaryColor, surface),
          'brand text on $where': (t.textBrandTextColor, surface),
          'negative text on $where': (t.utilityNegativeColor, surface),
          'error text on $where': (t.severityNegativeColor, surface),
        },
        'link on primary background': (t.utilityLinkColor, primary),
        'placeholder in a field': (t.textPlaceholder, card),
        'text on primary': (t.onPrimaryColor, t.primaryColor),
        'token text on primary': (t.textColorOnPrimaryColor, t.primaryColor),
        'text on primary button': (AppThemeData.readableOn(t.buttonPrimaryColor), t.buttonPrimaryColor),
        'text on destructive': (AppThemeData.readableOn(t.severityNegativeColor), t.severityNegativeColor),
      };
      for (final MapEntry(key: pair, value: (text, surface)) in pairs.entries) {
        test(pair, () {
          expect(contrastRatio(text, surface), greaterThanOrEqualTo(_aaNormalText));
        });
      }
    });
  }

  test("an app's own brand colour gets readable text", () {
    for (final brand in [Colors.yellow, Colors.teal, Colors.pink, Colors.lightGreen, const Color(0xFF0F766E)]) {
      final t = LightTheme.self().copyWith(primaryColor: brand);
      expect(contrastRatio(t.onPrimaryColor, brand), greaterThanOrEqualTo(_aaNormalText), reason: '$brand');
    }
  });
}
