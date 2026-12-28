import 'package:flutter/material.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/utils/date_time_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final date = DateTime(2026, 12, 23, 9, 5);
  final now = DateTime.now();

  Future<LocalizedDateTimeUtils> formatterFor(WidgetTester tester, Locale locale) async {
    final utils = LocalizedDateTimeUtils();
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            utils.init(context);
            return const SizedBox();
          },
        ),
      ),
    );
    return utils;
  }

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('every LocalizedDateTimeUtils format works in ${locale.languageCode}', (tester) async {
      final f = await formatterFor(tester, locale);
      final outputs = [
        f.formatJaFullDate(date),
        f.formatJaFullDateTime(date),
        f.formatJaFullDateWithWeekday(date),
        f.formatJaFullDateTimeWithWeekday(date),
        f.formatJaShortDate(date),
        f.formatJaShortDateWithWeekday(date),
        f.formatJaShortDateTimeWithWeekday(date),
        f.formatJaRelativeDate(now),
        f.formatJaRelativeDate(now.subtract(const Duration(days: 1))),
        f.formatJaRelativeDate(now.add(const Duration(days: 1))),
        f.formatJaRelativeDate(date),
        f.formatJaRelativeDateTime(now),
        f.formatJaRelativeDateTime(now.subtract(const Duration(days: 1))),
        f.formatJaRelativeDateTime(date),
        f.formatJaRelativeDateTimeOnlyToday(now),
        f.formatJaRelativeDateTimeOnlyToday(date),
        f.formatBirthDate(DateTime(1990, 4, 2)),
        f.formatAgeWithBirthDate(DateTime(1990, 4, 2), referenceDate: date),
        for (var d = 0; d < 7; d++) f.getWeekdayJa(date.add(Duration(days: d))),
      ];
      expect(outputs.every((s) => s.isNotEmpty), isTrue);
      expect(f.formatJaFullDate(date), contains('2026'));
      expect(f.formatAgeWithBirthDate(DateTime(1990, 4, 2), referenceDate: date), contains('36'));
      // Seven distinct weekday names.
      expect({for (var d = 0; d < 7; d++) f.getWeekdayJa(date.add(Duration(days: d)))}, hasLength(7));
    });
  }

  test('string extensions parse and format API dates', () {
    const api = '2026-12-23T09:05:00';
    expect(api.parseAuto(), isNotNull);
    expect('2026/12/23'.parseSlashDate(), DateTime(2026, 12, 23));
    // A day-first date is not a yyyy/M/d date (it used to come back as
    // DateTime(23, 12, 2026), rolled over into year 28); parseAuto reads it.
    expect('23/12/2026'.parseSlashDate(), isNull);
    expect('23/12/2026'.parseAuto(), DateTime(2026, 12, 23));
    for (final s in [
      api.parseAndFormat(),
      api.toJaFullDate(),
      api.toJaFullDateWithWeekday(),
      api.toJaShortDate(),
      api.toJaShortDateWithWeekday(),
      api.toJaRelativeDate(),
      api.toSlashDate(),
      '1990-04-02'.toBirthDate(),
      '1990-04-02'.toAgeWithBirthDate(),
      api.toDateApi(),
      api.toTextDate(),
      api.toDateMonthYear(),
    ]) {
      expect(s, isA<String>());
    }
    expect(''.parseAuto(), isNull);
    expect('not a date'.toSlashDate(), isA<String>());
  });

  test('DateTimeUtils day helpers', () {
    expect(DateTimeUtils.isToday(now), isTrue);
    expect(DateTimeUtils.isYesterday(now.subtract(const Duration(days: 1))), isTrue);
    expect(DateTimeUtils.isTomorrow(now.add(const Duration(days: 1))), isTrue);
    expect(DateTimeUtils.isSameDay(date, date.add(const Duration(hours: 1))), isTrue);
    expect(DateTimeUtils.compareDates(date, date.add(const Duration(days: 1))), lessThan(0));
    expect(DateTimeUtils.startOfDay(date).hour, 0);
    expect(DateTimeUtils.endOfDay(date).hour, 23);
    expect(DateTimeUtils.startOfMonth(date).day, 1);
    expect(DateTimeUtils.endOfMonth(date).day, 31);
    expect(DateTimeUtils.calculateAge(DateTime(1990, 12, 24), referenceDate: date), 35);
    expect(DateTimeUtils.formatTime(date), contains('09'));
    expect(DateTimeUtils.formatDateTimeApi(date), contains('2026'));
    expect(DateTimeUtils.formatSlashDateTimeFormat(date), contains('2026'));
    expect(DateTimeUtils.formatCustom(date, 'yyyy'), '2026');
    expect(DateTimeUtils.formatAgeWithUnit(dob: DateTime(1990, 4, 2)), isNotEmpty);
    expect(DateTimeUtils.formatAgeWithUnit(), isA<String>());
    expect(DateTimeUtils.formatJaRelativeDateTime(now), isNotEmpty);
    expect(DateTimeUtils.formatJaRelativeDateTime(date), isNotEmpty);
    expect(DateTimeUtils.formatJaShortDateTimeWithWeekday(date), isNotEmpty);
    expect(DateTimeUtils.parseAuto('2026/12/23'), isNotNull);
    expect(DateTimeUtils.parseAuto('garbage'), isNull);
    expect(DateTimeUtils.parseSlashDate(null), isNull);
  });
}
