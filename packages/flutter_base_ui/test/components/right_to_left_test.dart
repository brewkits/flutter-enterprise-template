import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/animate_tab_button.dart';
import 'package:flutter_base_ui/components/dropdown/helper_text_widget.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(WidgetTester tester, TextDirection direction, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light.toAppThemeData().toThemeData(),
      home: Directionality(
        textDirection: direction,
        child: Scaffold(body: Center(child: SizedBox(width: 300, child: child))),
      ),
    ),
  );

  for (final direction in TextDirection.values) {
    testWidgets('the tab marker lies behind the selected tab, ${direction.name}', (tester) async {
      for (var selected = 0; selected < 3; selected++) {
        await show(
          tester,
          direction,
          AnimatedTabButton(tabs: const ['A', 'B', 'C'], selectedIndex: selected, onTabChanged: (_) {}),
        );
        await tester.pumpAndSettle();
        final marker = tester.getCenter(find.byType(FractionallySizedBox)).dx;
        expect(marker, moreOrLessEquals(tester.getCenter(find.text('ABC'[selected])).dx, epsilon: 1));
      }
    });

    testWidgets('helper text begins where reading begins, ${direction.name}', (tester) async {
      await show(tester, direction, const DropdownHelperText(showHelperText: true, helperText: 'Hint'));
      final text = tester.getRect(find.text('Hint'));
      final box = tester.getRect(find.byType(DropdownHelperText));
      expect(
        direction == TextDirection.ltr ? text.left - box.left : box.right - text.right,
        lessThan(1),
      );
    });
  }

  testWidgets('only icons that point along the text are mirrored', (tester) async {
    await show(
      tester,
      TextDirection.rtl,
      Column(children: [ImageLoader.fromSvg(AppIcons.back), ImageLoader.fromSvg(AppIcons.close)]),
    );
    expect(tester.widgetList<SvgPicture>(find.byType(SvgPicture)).map((s) => s.matchTextDirection), [true, false]);
  });
}
