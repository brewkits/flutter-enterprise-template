import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/button/app_buttons.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Helper to build a scenario wrapped in a 360-wide constrained box so
  // buttons (which default to full-width) render at a predictable size.
  Widget constrainedBox(Widget child) => SizedBox(width: 360, child: child);

  group('Button Styles Golden Tests', () {
    // ── Text Buttons ──────────────────────────────────────────────────────────
    goldenTest(
      'Text buttons — all styles in Light mode',
      fileName: 'button_text_light',
      pumpBeforeTest: (tester) async =>
          tester.pump(const Duration(milliseconds: 500)),
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Primary — Default',
            child: constrainedBox(
              PrimaryButton(text: 'Primary', onPressed: () {}),
            ),
          ),
          GoldenTestScenario(
            name: 'Primary — Loading',
            child: constrainedBox(
              const PrimaryButton(text: 'Primary', isLoading: true),
            ),
          ),
          GoldenTestScenario(
            name: 'Primary — Disabled',
            child: constrainedBox(
              const PrimaryButton(text: 'Primary', isDisabled: true),
            ),
          ),
          GoldenTestScenario(
            name: 'Secondary — Default',
            child: constrainedBox(
              SecondaryButton(text: 'Secondary', onPressed: () {}),
            ),
          ),
          GoldenTestScenario(
            name: 'Secondary — Disabled',
            child: constrainedBox(
              const SecondaryButton(text: 'Secondary', isDisabled: true),
            ),
          ),
          GoldenTestScenario(
            name: 'Destructive — Default',
            child: constrainedBox(
              DestructiveButton(text: 'Delete', onPressed: () {}),
            ),
          ),
          GoldenTestScenario(
            name: 'Outline — Default',
            child: constrainedBox(
              OutlineButton(text: 'Outline', onPressed: () {}),
            ),
          ),
          GoldenTestScenario(
            name: 'Ghost — Default',
            child: constrainedBox(GhostButton(text: 'Ghost', onPressed: () {})),
          ),
        ],
      ),
    );

    goldenTest(
      'Text buttons — all styles in Dark mode',
      fileName: 'button_text_dark',
      pumpBeforeTest: (tester) async =>
          tester.pump(const Duration(milliseconds: 500)),
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Primary — Dark',
            child: Theme(
              data: ThemeData.dark(),
              child: constrainedBox(
                PrimaryButton(text: 'Primary', onPressed: () {}),
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Secondary — Dark',
            child: Theme(
              data: ThemeData.dark(),
              child: constrainedBox(
                SecondaryButton(text: 'Secondary', onPressed: () {}),
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Destructive — Dark',
            child: Theme(
              data: ThemeData.dark(),
              child: constrainedBox(
                DestructiveButton(text: 'Delete', onPressed: () {}),
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Outline — Dark',
            child: Theme(
              data: ThemeData.dark(),
              child: constrainedBox(
                OutlineButton(text: 'Outline', onPressed: () {}),
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Ghost — Dark',
            child: Theme(
              data: ThemeData.dark(),
              child: constrainedBox(
                GhostButton(text: 'Ghost', onPressed: () {}),
              ),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'Text buttons — RTL layout',
      fileName: 'button_text_rtl',
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Primary — RTL',
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: constrainedBox(
                PrimaryButton(text: 'أضف', onPressed: () {}),
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Secondary — RTL',
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: constrainedBox(
                SecondaryButton(text: 'إلغاء', onPressed: () {}),
              ),
            ),
          ),
        ],
      ),
    );

    // ── Icon-Only Buttons ─────────────────────────────────────────────────────
    goldenTest(
      'Icon-only buttons — all styles',
      fileName: 'button_icon_only',
      pumpBeforeTest: (tester) async =>
          tester.pump(const Duration(milliseconds: 500)),
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Primary Icon',
            child: PrimaryIconButton(icon: Icons.add, onPressed: () {}),
          ),
          GoldenTestScenario(
            name: 'Secondary Icon',
            child: SecondaryIconButton(icon: Icons.edit, onPressed: () {}),
          ),
          GoldenTestScenario(
            name: 'Destructive Icon',
            child: DestructiveIconButton(icon: Icons.delete, onPressed: () {}),
          ),
          GoldenTestScenario(
            name: 'Outline Icon',
            child: OutlineIconButton(icon: Icons.share, onPressed: () {}),
          ),
          GoldenTestScenario(
            name: 'Ghost Icon',
            child: GhostIconButton(icon: Icons.more_vert, onPressed: () {}),
          ),
          GoldenTestScenario(
            name: 'Primary Icon — Disabled',
            child: const PrimaryIconButton(icon: Icons.add, isDisabled: true),
          ),
          GoldenTestScenario(
            name: 'Primary Icon — Loading',
            child: const PrimaryIconButton(icon: Icons.add, isLoading: true),
          ),
        ],
      ),
    );
  });
}
