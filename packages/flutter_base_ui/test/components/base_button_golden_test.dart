import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/button/base_button.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_test/flutter_test.dart';

// ── Helpers ───────────────────────────────────────────────────────────────────

/// Wraps a widget in a properly-themed MaterialApp so tokens are resolved.
Widget _themed(Widget child, {Brightness brightness = Brightness.light}) {
  return SizedBox(
    width: 220,
    child: Theme(
      data: brightness == Brightness.light
          ? AppTheme.light.toAppThemeData().toThemeData()
          : AppTheme.dark.toAppThemeData().toThemeData(),
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    ),
  );
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  group('BaseButton Golden Tests — Light Theme', () {
    goldenTest(
      'renders all style variants',
      fileName: 'base_button_variants_light',
      pumpBeforeTest: pumpOnce,
      builder: () => GoldenTestGroup(
        columns: 2,
        children: [
          GoldenTestScenario(
            name: 'Primary',
            child: _themed(const BaseButton(text: 'Primary Button')),
          ),
          GoldenTestScenario(
            name: 'Secondary',
            child: _themed(
              const BaseButton(
                text: 'Secondary',
                buttonStyle: AppButtonStyle.secondary,
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Ghost',
            child: _themed(
              const BaseButton(
                text: 'Ghost Button',
                buttonStyle: AppButtonStyle.ghost,
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Outline',
            child: _themed(
              const BaseButton(
                text: 'Outline Button',
                buttonStyle: AppButtonStyle.outline,
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Destructive',
            child: _themed(
              const BaseButton(
                text: 'Delete',
                buttonStyle: AppButtonStyle.destructive,
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Disabled',
            child: _themed(
              const BaseButton(text: 'Disabled', isDisabled: true),
            ),
          ),
          GoldenTestScenario(
            name: 'Loading',
            child: _themed(
              const BaseButton(text: 'Loading…', isLoading: true),
            ),
          ),
          GoldenTestScenario(
            name: 'With Icon',
            child: _themed(
              const BaseButton(
                text: 'Add to Cart',
                icon: Icons.shopping_cart,
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Icon Only',
            child: _themed(
              BaseButton.iconOnly(icon: Icons.favorite),
            ),
          ),
          GoldenTestScenario(
            name: 'Full Width',
            child: _themed(
              const BaseButton(
                text: 'Full Width',
              ),
            ),
          ),
        ],
      ),
    );
  });

  group('BaseButton Golden Tests — Dark Theme', () {
    goldenTest(
      'renders all style variants (dark)',
      fileName: 'base_button_variants_dark',
      pumpBeforeTest: pumpOnce,
      builder: () => GoldenTestGroup(
        columns: 2,
        children: [
          GoldenTestScenario(
            name: 'Primary / Dark',
            child: _themed(
              const BaseButton(text: 'Primary Button'),
              brightness: Brightness.dark,
            ),
          ),
          GoldenTestScenario(
            name: 'Secondary / Dark',
            child: _themed(
              const BaseButton(
                text: 'Secondary',
                buttonStyle: AppButtonStyle.secondary,
              ),
              brightness: Brightness.dark,
            ),
          ),
          GoldenTestScenario(
            name: 'Destructive / Dark',
            child: _themed(
              const BaseButton(
                text: 'Delete',
                buttonStyle: AppButtonStyle.destructive,
              ),
              brightness: Brightness.dark,
            ),
          ),
          GoldenTestScenario(
            name: 'Disabled / Dark',
            child: _themed(
              const BaseButton(text: 'Disabled', isDisabled: true),
              brightness: Brightness.dark,
            ),
          ),
        ],
      ),
    );
  });
}
