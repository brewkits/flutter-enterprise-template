import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/utils/date_time_utils.dart';
import 'package:flutter_base_ui/components/calendar/custom_calendar_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 4800);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    navigatorKey: rootNavigatorKey,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: SizedBox(height: 1400, child: child))),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    if (!GetIt.instance.isRegistered<LocalizedDateTimeUtils>()) {
      GetIt.instance.registerSingleton<LocalizedDateTimeUtils>(LocalizedDateTimeUtils());
    }
  });

  test('the default range is a year either side, and 29 February does not roll into March', () {
    final (first, last) = CustomCalendarPicker.defaultRange(DateTime(2028, 2, 29, 15));
    expect(first, DateTime(2027, 2, 28));
    expect(last, DateTime(2029, 2, 28));
    expect(CustomCalendarPicker.defaultRange(DateTime(2026, 12, 26)), (DateTime(2025, 12, 26), DateTime(2027, 12, 26)));
  });

  testWidgets('an app can open it on any range, e.g. a date of birth', (tester) async {
    final picker = CustomCalendarPicker(
      initialDateTime: DateTime(1990, 5, 30),
      firstDate: DateTime(1900),
      lastDate: DateTime(2010, 12, 31),
    );
    await _pump(tester, picker);

    await tester.tap(find.text('12').first);
    await tester.pumpAndSettle();

    expect(picker.dateTimeNotifier.value, DateTime(1990, 5, 12));
  });

  testWidgets('a start date outside the range opens on the nearest allowed date', (tester) async {
    final picker = CustomCalendarPicker(
      initialDateTime: DateTime(2030, 6, 15, 9, 30),
      firstDate: DateTime(2026),
      lastDate: DateTime(2026, 12, 31),
    );
    await _pump(tester, picker);

    expect(picker.dateTimeNotifier.value, DateTime(2026, 12, 31, 9, 30));
  });
}
