import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_ui/components/app_bar/app_app_bars.dart';
import 'package:flutter_base_ui/components/app_bar/title_action_appbar.dart';
import 'package:flutter_base_ui/components/bottom_bar/base_bottom_nav_bar.dart';
import 'package:flutter_base_ui/components/bottom_bar/bottom_nav_item.dart';
import 'package:flutter_base_ui/components/button/app_buttons.dart';
import 'package:flutter_base_ui/components/checkbox/checkbox_widget.dart';
import 'package:flutter_base_ui/components/dialog/error_dialog.dart';
import 'package:flutter_base_ui/components/dialog/two_button_dialog.dart';
import 'package:flutter_base_ui/components/dropdown/base_dropdown_field.dart';
import 'package:flutter_base_ui/components/dropdown/base_dropdown_item.dart';
import 'package:flutter_base_ui/components/error_widget.dart';
import 'package:flutter_base_ui/components/input_text_field.dart';
import 'package:flutter_base_ui/components/radio_button/radio_widget.dart';
import 'package:flutter_base_ui/components/tab/app_chip_tab_bars.dart';
import 'package:flutter_base_ui/components/tab/chip_tab_item.dart';
import 'package:flutter_base_ui/components/tab/multi_select_chip_group.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/sdui/sdui_renderer.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_test/flutter_test.dart';

/// Each shared component on its own, in both themes, at normal and double
/// text size on a 360-wide phone: nothing overflows, text can be read, and
/// what can be tapped is large enough and has a name.
void main() {
  setUpAll(() async {
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final roboto = FontLoader('Roboto')
      ..addFont(File('$fonts/Roboto-Regular.ttf').readAsBytes().then(ByteData.sublistView))
      ..addFont(File('$fonts/Roboto-Bold.ttf').readAsBytes().then(ByteData.sublistView));
    await roboto.load();
  });

  void none() {}
  Widget bar(PreferredSizeWidget bar) => Scaffold(appBar: bar);
  Widget body(Widget child) => Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(16), child: child)));
  final components = <String, Widget Function()>{
    'primary button': () => body(PrimaryButton(text: 'Save changes', onPressed: none)),
    'secondary button': () => body(SecondaryButton(text: 'Cancel', onPressed: none)),
    'destructive button': () => body(DestructiveButton(text: 'Delete account', onPressed: none)),
    'ghost button': () => body(GhostButton(text: 'More', onPressed: none)),
    'outline button': () => body(OutlineButton(text: 'More', onPressed: none)),
    'input': () => body(InputTextField(controller: TextEditingController(text: 'alice@example.com'), title: 'Email', hintText: 'Email')),
    'empty input': () => body(InputTextField(controller: TextEditingController(), title: 'Email', hintText: 'Enter your email')),
    'password': () => body(InputTextField(controller: TextEditingController(text: 'x'), title: 'Password', obscureText: true)),
    'error view': () => body(ErrorViewWidget(message: 'Something went wrong. Please try again.', onRetry: none)),
    'error dialog': () => body(const ErrorDialog(content: 'Something went wrong')),
    'two button dialog': () => body(TwoButtonDialog(title: 'Delete?', content: 'This cannot be undone', onRightButtonPressed: none)),
    'bottom bar': () => Scaffold(
      bottomNavigationBar: BaseBottomNavBar(
        currentIndex: 0,
        onTap: (_) {},
        items: [
          for (final label in ['Home', 'Inbox', 'Settings'])
            BottomNavItem(selectedIconPath: AppIcons.search, unselectedIconPath: AppIcons.search, label: label, badgeCount: 3),
        ],
      ),
    ),
    'fixed chips': () => body(
      FixedChipTabBar<int>(items: const [ChipTabItem(label: 'Open'), ChipTabItem(label: 'Closed')], selectedIndex: 0, onTap: (_, _) {}),
    ),
    'scrolling chips': () => body(
      ScrollableChipTabBar<int>(items: const [ChipTabItem(label: 'Open'), ChipTabItem(label: 'Closed')], selectedIndex: 0, onTap: (_, _) {}),
    ),
    'choice chips': () => body(
      MultiSelectChipGroup<int>(items: const [ChipTabItem(label: 'Open'), ChipTabItem(label: 'Closed')], selectedIndices: const [1], onChanged: (_, _) {}),
    ),
    'checkbox': () => body(MultipleChoiceCheckboxGroup(options: const ['Email', 'Phone'], onChanged: (_) {})),
    'radio': () => body(SingleChoiceRadioGroup(options: const ['Email', 'Phone'], onChanged: (_) {})),
    'dropdown': () => body(
      BaseDropdownField<int>(value: null, items: const [BaseDropdownItem(id: '1', label: 'Hanoi', value: 1)], onChanged: (_) {}, hintText: 'City'),
    ),
    'bar 1': () => bar(BaseAppBarStyles.style1(title: 'Orders', actionButtonText: 'New', onActionButtonPressed: none)),
    'bar 4': () => bar(BaseAppBarStyles.style4(title: 'Orders', onTitlePressed: none)),
    'bar 7': () => bar(BaseAppBarStyles.style7(title: 'Orders', onBackButtonPressed: none)),
    'bar 8': () => bar(BaseAppBarStyles.style8(actionButtonText: 'Save', onActionButtonPressed: none)),
    'title bar': () => bar(TitleActionAppbar(title: 'Orders', onActionPressed: none)),
    'server banner': () => body(
      const SDUIRenderer(
        json: {
          'type': 'banner',
          'props': {'text': 'Sale', 'color': '#59B68E', 'onTap': {'type': 'navigate', 'path': '/home'}},
        },
      ),
    ),
  };

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('${theme.name}, ${scale}x', (tester) async {
        final semantics = tester.ensureSemantics();
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final found = <String>[];
        for (final MapEntry(key: name, value: build) in components.entries) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            MaterialApp(
              navigatorKey: rootNavigatorKey,
              theme: theme.toAppThemeData().toThemeData(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const SizedBox(),
            ),
          );
          // On a page of its own: the text styles read the theme from the
          // navigator, which has to be there first.
          rootNavigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => build())).ignore();
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          final overflow = tester.takeException();
          if (overflow != null) found.add('$name: ${'$overflow'.split('\n').first}');
          for (final guideline in [androidTapTargetGuideline, labeledTapTargetGuideline, textContrastGuideline]) {
            final result = await guideline.evaluate(tester);
            if (!result.passed) found.add('$name: ${result.reason!.replaceAll('\n', ' ')}');
          }
        }
        expect(found, isEmpty, reason: found.join('\n'));
        semantics.dispose();
      });
    }
  }
}
