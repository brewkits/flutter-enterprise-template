import 'package:flutter/material.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/theme/dark_theme.dart';
import 'package:flutter_base_ui/theme/light_theme.dart';
import 'package:flutter_test/flutter_test.dart';

/// A representative slice of AppThemeData's ~60 colour fields. copyWith and
/// lerp are written out field by field in both themes, which is exactly the
/// shape where a copy-paste slip assigns the wrong source field, so these
/// probe several unrelated groups rather than just the first one.
List<Color> _sample(AppThemeData t) => [
  t.primaryColor,
  t.primaryHoverColor,
  t.textPrimaryTextColor,
  t.textSecondaryTextColor,
  t.utilityIconColor,
  t.utilityLinkColor,
  t.backgroundPrimaryBackgroundColor,
  t.backgroundSecondaryBackgroundColor,
  t.severityPositiveColor,
];

void main() {
  group('AppTheme.toAppThemeData', () {
    test('maps each enum value onto its theme implementation', () {
      expect(AppTheme.light.toAppThemeData(), isA<LightTheme>());
      expect(AppTheme.dark.toAppThemeData(), isA<DarkTheme>());
    });

    test('light and dark do not resolve to the same palette', () {
      expect(_sample(LightTheme.self()), isNot(_sample(DarkTheme.self())));
    });
  });

  group('copyWith', () {
    // AppThemeData declares copyWith with every token, so it also works
    // through the abstract type (see the polymorphic test below).
    test('copyWith works through AppThemeData, as an app brands the base', () {
      final AppThemeData base = LightTheme.self();
      final branded = base.copyWith(primaryColor: const Color(0xFF0F766E));
      expect(branded.primaryColor, const Color(0xFF0F766E));
      expect(branded.cardColor, base.cardColor);
    });

    test('with no arguments preserves every sampled field', () {
      expect(_sample(LightTheme.self().copyWith()),
          _sample(LightTheme.self()));
      expect(_sample(DarkTheme.self().copyWith()),
          _sample(DarkTheme.self()));
    });

    test(
      'changes only the field it is given — the field-by-field body makes it '
      'easy to wire an override to the wrong target',
      () {
        const sentinel = Color(0xFF123456);

        final light = LightTheme.self();
        final lightCopy =
            light.copyWith(primaryColor: sentinel);
        expect(lightCopy.primaryColor, sentinel);
        expect(
          lightCopy.primaryHoverColor,
          light.primaryHoverColor,
          reason: 'LightTheme leaked primaryColor into the hover colour',
        );
        expect(lightCopy.textPrimaryTextColor, light.textPrimaryTextColor);

        final dark = DarkTheme.self();
        final darkCopy = dark.copyWith(primaryColor: sentinel);
        expect(darkCopy.primaryColor, sentinel);
        expect(
          darkCopy.primaryHoverColor,
          dark.primaryHoverColor,
          reason: 'DarkTheme leaked primaryColor into the hover colour',
        );
        expect(
          darkCopy.backgroundPrimaryBackgroundColor,
          dark.backgroundPrimaryBackgroundColor,
        );
      },
    );

    test('an override on a later field lands on that field', () {
      // The copyWith parameters are named differently from the fields they
      // set (linkColor -> utilityLinkColor), so this also pins that mapping.
      const sentinel = Color(0xFF654321);
      final light = LightTheme.self();
      final copied = light.copyWith(linkColor: sentinel);

      expect(copied.utilityLinkColor, sentinel);
      expect(copied.primaryColor, light.primaryColor);
      expect(copied.utilityIconColor, light.utilityIconColor);
    });

    test('a background override does not bleed into a neighbouring slot', () {
      const sentinel = Color(0xFF0A0B0C);
      final dark = DarkTheme.self();
      final copied =
          dark.copyWith(primaryBackgroundColor: sentinel);

      expect(copied.backgroundPrimaryBackgroundColor, sentinel);
      expect(
        copied.backgroundPrimaryBackgroundHoverColor,
        dark.backgroundPrimaryBackgroundHoverColor,
      );
      expect(
        copied.backgroundSecondaryBackgroundColor,
        dark.backgroundSecondaryBackgroundColor,
      );
    });
  });

  group('lerp', () {
    test('t = 0 yields the starting palette', () {
      final light = LightTheme.self();
      final lerped = light.lerp(DarkTheme.self(), 0) as AppThemeData;

      expect(_sample(lerped), _sample(light));
    });

    test('t = 1 yields the destination palette', () {
      final dark = DarkTheme.self();
      final lerped = LightTheme.self().lerp(dark, 1) as AppThemeData;

      expect(_sample(lerped), _sample(dark));
    });

    test('an intermediate t sits between the endpoints', () {
      final light = LightTheme.self();
      final dark = DarkTheme.self();
      final mid = light.lerp(dark, 0.5) as AppThemeData;

      expect(
        Color.lerp(light.primaryColor, dark.primaryColor, 0.5),
        mid.primaryColor,
      );
    });

    test(
      'a foreign extension returns this unchanged — ThemeData.lerp hands over '
      'whatever extension shares the key, so blindly casting would throw '
      'during a theme animation',
      () {
        final light = LightTheme.self();

        expect(light.lerp(null, 0.5), same(light));
        expect(light.lerp(_ForeignExtension(), 0.5), same(light));
      },
    );

    test('preserves the receiver type', () {
      expect(LightTheme.self().lerp(DarkTheme.self(), 0.5), isA<LightTheme>());
      expect(DarkTheme.self().lerp(LightTheme.self(), 0.5), isA<DarkTheme>());
    });
  });

  group('ThemeData integration', () {
    testWidgets('a registered extension is what context.theme resolves', (
      tester,
    ) async {
      late AppThemeData resolved;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [DarkTheme.self()]),
          home: Builder(
            builder: (context) {
              resolved = Theme.of(context).extension<AppThemeData>()!;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(resolved, isA<DarkTheme>());
      expect(_sample(resolved), _sample(DarkTheme.self()));
    });
  });
}

/// Stands in for an unrelated ThemeExtension reaching lerp.
class _ForeignExtension extends ThemeExtension<AppThemeData> {
  @override
  ThemeExtension<AppThemeData> copyWith() => this;

  @override
  ThemeExtension<AppThemeData> lerp(
    covariant ThemeExtension<AppThemeData>? other,
    double t,
  ) => this;
}
