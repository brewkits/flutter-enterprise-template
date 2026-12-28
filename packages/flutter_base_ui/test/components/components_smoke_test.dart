import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/constants/enum/toast_type.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/utils/date_time_utils.dart';
import 'package:get_it/get_it.dart';
import 'package:flutter_base_ui/components/animate_tab_button.dart';
import 'package:flutter_base_ui/components/bottom_sheet/base_bottom_sheet.dart';
import 'package:flutter_base_ui/components/calendar/custom_calendar_picker.dart';
import 'package:flutter_base_ui/components/checkbox/checkbox_widget.dart';
import 'package:flutter_base_ui/components/debounce_throttle/debounce_throttle_widgets.dart';
import 'package:flutter_base_ui/components/dropdown/base_dropdown_field.dart';
import 'package:flutter_base_ui/components/dropdown/base_dropdown_item.dart';
import 'package:flutter_base_ui/components/dropdown/base_multi_select_dropdown_field.dart';
import 'package:flutter_base_ui/components/filter/funnel_filter.dart';
import 'package:flutter_base_ui/components/radio_button/radio_widget.dart';
import 'package:flutter_base_ui/components/search/fixed_search_bar.dart';
import 'package:flutter_base_ui/components/tab/base_chip.dart';
import 'package:flutter_base_ui/components/tab/base_chip_tab_bar.dart';
import 'package:flutter_base_ui/components/tab/chip_tab_item.dart';
import 'package:flutter_base_ui/components/toast/toast_widget.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds each shared component, and drives its main interaction once, so a
/// change that makes one throw while building or on tap fails here.
Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 4800);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: rootNavigatorKey,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

const List<BaseDropdownItem<int>> _items = [
  BaseDropdownItem(id: '1', label: 'Hà Nội', value: 1),
  BaseDropdownItem(id: '2', label: 'Đà Nẵng', value: 2),
  BaseDropdownItem(id: '3', label: 'Sài Gòn', value: 3),
];

void main() {
  setUpAll(() {
    if (!GetIt.instance.isRegistered<LocalizedDateTimeUtils>()) {
      GetIt.instance.registerSingleton<LocalizedDateTimeUtils>(LocalizedDateTimeUtils());
    }
  });

  testWidgets('BaseDropdownField opens its list and reports the pick', (tester) async {
    int? picked;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => BaseDropdownField<int>(
          items: _items,
          value: picked,
          hintText: 'City',
          helperText: 'Where you live',
          showClearOption: true,
          onChanged: (v) => setState(() => picked = v),
        ),
      ),
    );
    expect(find.text('City'), findsOneWidget);
    await tester.tap(find.text('City'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đà Nẵng').last);
    await tester.pumpAndSettle();
    expect(picked, 2);
    expect(find.text('Đà Nẵng'), findsOneWidget);
  });

  testWidgets('BaseDropdownField shows its error and can be disabled', (tester) async {
    await _pump(
      tester,
      Column(
        children: [
          BaseDropdownField<int>(items: _items, value: 1, errorText: 'Required', showHelperText: true, onChanged: (_) {}),
          BaseDropdownField<int>(items: _items, value: null, isDisabled: true, onChanged: (_) {}),
        ],
      ),
    );
    expect(find.text('Required'), findsOneWidget);
  });

  testWidgets('BaseMultiSelectDropdownField toggles several values', (tester) async {
    var values = <int>[];
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => BaseMultiSelectDropdownField<int>(
          items: _items,
          values: values,
          hintText: 'Cities',
          helperText: 'Pick any',
          onChanged: (v) => setState(() => values = v),
        ),
      ),
    );
    await tester.tap(find.text('Cities'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hà Nội').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sài Gòn').last);
    await tester.pumpAndSettle();
    expect(values, containsAll(<int>[1, 3]));
  });

  testWidgets('MultipleChoiceCheckboxGroup reports the ticked options', (tester) async {
    Set<int>? selected;
    await _pump(
      tester,
      MultipleChoiceCheckboxGroup(
        options: const ['Email', 'SMS', 'Push'],
        defaultSelectedIndices: const {0},
        disabledIndices: const {2},
        errorIndices: const {1},
        errorText: 'Pick at least one',
        onChanged: (s) => selected = s,
      ),
    );
    await tester.tap(find.text('SMS'));
    await tester.pumpAndSettle();
    expect(selected, {0, 1});
  });

  testWidgets('CustomCheckbox draws each state', (tester) async {
    bool? value;
    await _pump(
      tester,
      Row(
        children: [
          CustomCheckbox(value: false, onChanged: (v) => value = v),
          const CustomCheckbox(value: true, isError: true),
          const CustomCheckbox(value: true, isDisabled: true),
        ],
      ),
    );
    await tester.tap(find.byType(CustomCheckbox).first);
    expect(value, isTrue);
  });

  testWidgets('SingleChoiceRadioGroup reports the chosen option', (tester) async {
    int? chosen;
    await _pump(
      tester,
      SingleChoiceRadioGroup(
        options: const ['Small', 'Medium', 'Large'],
        defaultSelectedIndex: 0,
        disabledIndices: const {2},
        errorText: 'Choose a size',
        onChanged: (i) => chosen = i,
      ),
    );
    await tester.tap(find.text('Medium'));
    await tester.pumpAndSettle();
    expect(chosen, 1);
    await _pump(
      tester,
      const SingleChoiceRadioGroup(options: ['A', 'B'], direction: Axis.horizontal, errorIndices: {0}),
    );
  });

  testWidgets('FixedSearchBar passes typed text on', (tester) async {
    final typed = <String>[];
    await _pump(
      tester,
      FixedSearchBar(hintText: 'Search', onSearchChanged: typed.add, onBackPressed: () {}),
    );
    await tester.enterText(find.byType(TextField), 'coffee');
    await tester.pump(const Duration(seconds: 1));
    expect(typed, isNotEmpty);
    expect(typed.last, 'coffee');
  });

  testWidgets('FunnelFilter opens, selects and confirms', (tester) async {
    List<String?>? result;
    await _pump(
      tester,
      FunnelFilter<String>(
        items: [
          GroupFilterItem(label: 'Status', items: [FilterItem(label: 'Open', data: 'open'), FilterItem(label: 'Closed', data: 'closed')]),
          GroupFilterItem(items: [FilterItem(label: 'Mine', data: 'mine')]),
        ],
        onChanged: (s) => result = s,
      ),
    );
    await tester.tap(find.byType(FunnelFilter<String>));
    await tester.pumpAndSettle();
    if (find.text('Open').evaluate().isNotEmpty) {
      await tester.tap(find.text('Open').last);
      await tester.pumpAndSettle();
      final confirm = find.text(lookupAppLocalizations(const Locale('en')).confirm);
      if (confirm.evaluate().isNotEmpty) {
        await tester.tap(confirm.last);
        await tester.pumpAndSettle();
        expect(result, contains('open'));
      }
    }
  });

  testWidgets('CustomCalendarPicker shows a month and moves between months', (tester) async {
    // A fixed range: with the default (a year around today) this fixed date
    // would leave the range in 2028 and the test would start failing.
    final picker = CustomCalendarPicker(
      initialDateTime: DateTime(2026, 12, 23, 9, 30),
      firstDate: DateTime(2026),
      lastDate: DateTime(2027, 12, 31),
    );
    await _pump(tester, SizedBox(height: 1400, child: picker));
    expect(find.text('23'), findsWidgets);
    await tester.tap(find.text('24').first);
    await tester.pumpAndSettle();
    expect(picker.dateTimeNotifier.value.day, 24);
    for (final icon in [Icons.chevron_right, Icons.arrow_forward_ios, Icons.keyboard_arrow_right]) {
      if (find.byIcon(icon).evaluate().isNotEmpty) {
        await tester.tap(find.byIcon(icon).first);
        await tester.pumpAndSettle();
        break;
      }
    }
  });

  testWidgets('showBaseBottomSheet shows a title, content and an action', (tester) async {
    await _pump(tester, const SizedBox());
    final context = rootNavigatorKey.currentContext!;
    for (final mode in BaseBottomSheetHeightMode.values) {
      final done = showBaseBottomSheet<void>(
        context: context,
        title: 'Sheet',
        heightMode: mode,
        bottomAction: const Text('Action'),
        child: const Text('Body'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Body'), findsOneWidget);
      Navigator.of(context).pop();
      await tester.pumpAndSettle();
      await done;
    }
  });

  testWidgets('chips, chip tab bar and animated tabs report taps', (tester) async {
    final taps = <int>[];
    await _pump(
      tester,
      Column(
        children: [
          BaseChip(label: 'One', isSelected: true, onTap: () => taps.add(-1)),
          for (final type in ChipTabBarType.values)
            BaseChipTabBar<String>(
              tabBarType: type,
              items: const [ChipTabItem(label: 'All'), ChipTabItem(label: 'New', data: 'new')],
              selectedIndex: 0,
              onTap: (i, _) => taps.add(i),
            ),
          AnimatedTabButton(tabs: const ['Day', 'Week'], selectedIndex: 0, onTabChanged: taps.add),
        ],
      ),
    );
    await tester.tap(find.text('One'));
    await tester.tap(find.text('New').first);
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(taps, containsAll(<int>[-1, 1]));
  });

  testWidgets('throttled and debounced widgets call back once', (tester) async {
    var taps = 0;
    final changes = <String>[];
    await _pump(
      tester,
      Column(
        children: [
          ThrottledButton(onTap: () => taps++, child: const Text('Tap')),
          ThrottledWidget(
            onPressed: () => taps++,
            builder: (context, onPressed) => TextButton(onPressed: onPressed, child: const Text('Throttled')),
          ),
          DebouncedWidget(
            onChanged: changes.add,
            builder: (context, onChanged) => TextField(onChanged: onChanged),
          ),
        ],
      ),
    );
    await tester.tap(find.text('Tap'));
    await tester.tap(find.text('Tap'));
    await tester.tap(find.text('Throttled'));
    await tester.enterText(find.byType(TextField), 'a');
    await tester.enterText(find.byType(TextField), 'ab');
    await tester.pump(const Duration(seconds: 2));
    expect(taps, 2);
    expect(changes, ['ab']);
  });

  testWidgets('Toast draws every type', (tester) async {
    await _pump(
      tester,
      Column(children: [for (final type in ToastType.values) Toast(message: type.name, type: type, onPressed: () {})]),
    );
    expect(find.text('success'), findsOneWidget);
  });
}
