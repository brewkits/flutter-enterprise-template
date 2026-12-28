import 'package:core_utils/date_time_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('calculateAge', () {
    test('birthday already passed this year', () {
      expect(
        DateTimeUtils.calculateAge(
          DateTime(1990, 5, 30),
          referenceDate: DateTime(2024, 11, 4),
        ),
        34,
      );
    });

    test(
      'birthday not yet reached this year counts one year less — 満年齢 (and '
      "dayjs's diff) counts completed years, so a plain year subtraction "
      'overstates the age for most of the year',
      () {
        expect(
          DateTimeUtils.calculateAge(
            DateTime(1990, 12, 31),
            referenceDate: DateTime(2024),
          ),
          33,
        );
      },
    );

    test('on the birthday itself the year counts', () {
      expect(
        DateTimeUtils.calculateAge(
          DateTime(1990, 5, 30),
          referenceDate: DateTime(2024, 5, 30),
        ),
        34,
      );
    });

    test('the day before the birthday does not count', () {
      expect(
        DateTimeUtils.calculateAge(
          DateTime(1990, 5, 30),
          referenceDate: DateTime(2024, 5, 29),
        ),
        33,
      );
    });

    test('same calendar year as birth is age 0', () {
      expect(
        DateTimeUtils.calculateAge(
          DateTime(2024, 3, 2),
          referenceDate: DateTime(2024, 9, 2),
        ),
        0,
      );
    });
  });

  group('formatAgeWithBirthDate', () {
    test('renders 満年齢 with the slash-formatted birth date', () {
      expect(
        DateTimeUtils.formatAgeWithBirthDate(
          DateTime(1990, 5, 30),
          referenceDate: DateTime(2024, 11, 4),
        ),
        '34歳（1990/5/30生）',
      );
    });
  });

  group('parseSlashDate', () {
    test('parses yyyy/M/d', () {
      expect(DateTimeUtils.parseSlashDate('1990/5/30'), DateTime(1990, 5, 30));
    });

    test('parses zero-padded yyyy/MM/dd', () {
      expect(DateTimeUtils.parseSlashDate('1990/05/30'), DateTime(1990, 5, 30));
    });

    test('returns null for null and empty input', () {
      expect(DateTimeUtils.parseSlashDate(null), isNull);
      expect(DateTimeUtils.parseSlashDate(''), isNull);
    });

    test('returns null when the segment count is wrong', () {
      expect(DateTimeUtils.parseSlashDate('1990/5'), isNull);
      expect(DateTimeUtils.parseSlashDate('1990/5/30/12'), isNull);
    });

    test('returns null for non-numeric segments', () {
      expect(DateTimeUtils.parseSlashDate('nineteen/5/30'), isNull);
      // A day-first date or an impossible one is not a yyyy/M/d date; it
      // used to overflow into another day (DateTime(30, 9, 2025)).
      expect(DateTimeUtils.parseSlashDate('30/09/2025'), isNull);
      expect(DateTimeUtils.parseSlashDate('2025/2/30'), isNull);
      expect(DateTimeUtils.parseSlashDate('2025/13/1'), isNull);
    });
  });

  group('parseAuto', () {
    test('parses a slash date', () {
      expect(DateTimeUtils.parseAuto('1990/5/30'), DateTime(1990, 5, 30));
    });

    test('parses an ISO-8601 date', () {
      expect(DateTimeUtils.parseAuto('2025-09-30'), DateTime(2025, 9, 30));
    });

    // Regression: DateFormat.parse matched the 'yyyy-MM-dd' prefix of a
    // timestamp and dropped the time, and the literal '+07:00' pattern read
    // an offset timestamp as device-local time. These hold in any time zone.
    test('keeps the time and the instant of an API timestamp', () {
      expect(
        DateTimeUtils.parseAuto('2025-09-11T13:00:00.000Z'),
        DateTime.utc(2025, 9, 11, 13),
      );
      expect(
        DateTimeUtils.parseAuto('2025-09-11T13:00:00.00+07:00')!.toUtc(),
        DateTime.utc(2025, 9, 11, 6),
      );
      expect(DateTimeUtils.parseAuto('2025-09-11 13:00:00'), DateTime(2025, 9, 11, 13));
    });

    test('reads day-first dates as written, never as an overflowed slash date', () {
      expect(DateTimeUtils.parseAuto('30/09/2025'), DateTime(2025, 9, 30));
      expect(DateTimeUtils.parseAuto('2025/09/11 13:00'), DateTime(2025, 9, 11, 13));
    });

    test('returns null for null, empty and unparseable input', () {
      expect(DateTimeUtils.parseAuto(null), isNull);
      expect(DateTimeUtils.parseAuto(''), isNull);
      expect(DateTimeUtils.parseAuto('not a date at all'), isNull);
    });
  });

  group('formatSlashDate / formatBirthDate', () {
    test('do not zero-pad month and day', () {
      expect(DateTimeUtils.formatSlashDate(DateTime(1990, 5, 3)), '1990/5/3');
      expect(DateTimeUtils.formatBirthDate(DateTime(1990, 5, 3)), '1990/5/3生');
    });
  });

  group('day comparisons', () {
    // Regression (L2): a UTC timestamp from the API was compared field by
    // field with the local clock. Only meaningful when the machine is not on
    // UTC; run with e.g. TZ=Asia/Saigon to exercise it.
    test(
      'UTC timestamps are compared by local day',
      () {
        final now = DateTime.now();
        final localMidday = DateTime(now.year, now.month, now.day, 12);
        expect(DateTimeUtils.isToday(localMidday.toUtc()), isTrue);
        final localLate = DateTime(now.year, now.month, now.day, 23, 30);
        expect(DateTimeUtils.isToday(localLate.toUtc()), isTrue);
        final localEarly = DateTime(now.year, now.month, now.day, 0, 30);
        expect(DateTimeUtils.isToday(localEarly.toUtc()), isTrue);
        expect(
          DateTimeUtils.isYesterday(
            DateTime(now.year, now.month, now.day - 1, 23, 30).toUtc(),
          ),
          isTrue,
        );
        expect(
          DateTimeUtils.isTomorrow(
            DateTime(now.year, now.month, now.day + 1, 0, 30).toUtc(),
          ),
          isTrue,
        );
      },
      skip: DateTime.now().timeZoneOffset == Duration.zero
          ? 'machine is on UTC; run with TZ set to a non-UTC zone'
          : false,
    );

    test('isToday is true for now and false for other days', () {
      final now = DateTime.now();
      expect(DateTimeUtils.isToday(now), isTrue);
      expect(
        DateTimeUtils.isToday(now.subtract(const Duration(days: 2))),
        isFalse,
      );
    });

    test('isYesterday / isTomorrow', () {
      final now = DateTime.now();
      expect(
        DateTimeUtils.isYesterday(now.subtract(const Duration(days: 1))),
        isTrue,
      );
      expect(DateTimeUtils.isYesterday(now), isFalse);
      expect(
        DateTimeUtils.isTomorrow(now.add(const Duration(days: 1))),
        isTrue,
      );
      expect(DateTimeUtils.isTomorrow(now), isFalse);
    });

    test('isSameDay ignores the time component', () {
      expect(
        DateTimeUtils.isSameDay(
          DateTime(2025, 9, 30, 1, 2),
          DateTime(2025, 9, 30, 23, 59),
        ),
        isTrue,
      );
      expect(
        DateTimeUtils.isSameDay(DateTime(2025, 9, 30), DateTime(2025, 10)),
        isFalse,
      );
    });

    test('compareDates ignores time and orders by day', () {
      expect(
        DateTimeUtils.compareDates(
          DateTime(2025, 9, 30, 23),
          DateTime(2025, 9, 30, 1),
        ),
        0,
      );
      expect(
        DateTimeUtils.compareDates(DateTime(2025, 9, 29), DateTime(2025, 9, 30)),
        lessThan(0),
      );
      expect(
        DateTimeUtils.compareDates(DateTime(2025, 10), DateTime(2025, 9, 30)),
        greaterThan(0),
      );
    });
  });

  group('getWeekdayJa', () {
    test('maps Monday..Sunday onto 月..日', () {
      // 2025-09-29 is a Monday.
      const expected = ['月', '火', '水', '木', '金', '土', '日'];
      for (var i = 0; i < 7; i++) {
        expect(
          DateTimeUtils.getWeekdayJa(DateTime(2025, 9, 29).add(Duration(days: i))),
          expected[i],
        );
      }
    });
  });

  group('Japanese full-date formatters', () {
    // 2025-09-30 is a Tuesday (火).
    final tuesday = DateTime(2025, 9, 30, 13, 5);

    test('formatJaFullDate', () {
      expect(DateTimeUtils.formatJaFullDate(tuesday), '2025年9月30日');
    });

    test('formatJaFullDateTime zero-pads the time', () {
      expect(
        DateTimeUtils.formatJaFullDateTime(tuesday),
        '2025年9月30日 13:05',
      );
      expect(
        DateTimeUtils.formatJaFullDateTime(DateTime(2025, 9, 30, 9, 7)),
        '2025年9月30日 09:07',
      );
    });

    test('formatJaFullDateWithWeekday', () {
      expect(
        DateTimeUtils.formatJaFullDateWithWeekday(tuesday),
        '2025年9月30日(火)',
      );
    });

    test('formatJaFullDateTimeWithWeekday', () {
      expect(
        DateTimeUtils.formatJaFullDateTimeWithWeekday(tuesday),
        '2025年9月30日(火) 13:05',
      );
    });
  });

  group('Japanese short-date formatters', () {
    // 2025-09-04 is a Thursday (木).
    final thursday = DateTime(2025, 9, 4, 16, 41);

    test('formatJaShortDate omits the year', () {
      expect(DateTimeUtils.formatJaShortDate(thursday), '9月4日');
    });

    test('formatJaShortDateWithWeekday', () {
      expect(
        DateTimeUtils.formatJaShortDateWithWeekday(thursday),
        '9月4日(木)',
      );
    });

    test('formatJaShortDateTimeWithWeekday', () {
      expect(
        DateTimeUtils.formatJaShortDateTimeWithWeekday(thursday),
        '9月4日(木) 16:41',
      );
    });
  });

  group('Japanese relative formatters', () {
    test('formatJaRelativeDate maps today/yesterday/tomorrow', () {
      final now = DateTime.now();
      expect(DateTimeUtils.formatJaRelativeDate(now), '今日');
      expect(
        DateTimeUtils.formatJaRelativeDate(
          now.subtract(const Duration(days: 1)),
        ),
        '昨日',
      );
      expect(
        DateTimeUtils.formatJaRelativeDate(now.add(const Duration(days: 1))),
        '明日',
      );
    });

    test('formatJaRelativeDate falls back to the full date', () {
      expect(
        DateTimeUtils.formatJaRelativeDate(DateTime(2020, 1, 2)),
        '2020年1月2日',
      );
    });

    test('formatJaRelativeDateTime keeps the time for relative days', () {
      final todayAt = DateTime.now().copyWith(hour: 11, minute: 22);
      expect(DateTimeUtils.formatJaRelativeDateTime(todayAt), '今日 11:22');
    });

    test('formatJaRelativeDateTime falls back to short date+weekday', () {
      expect(
        DateTimeUtils.formatJaRelativeDateTime(DateTime(2025, 9, 4, 16, 41)),
        '9月4日(木) 16:41',
      );
    });
  });

  group('formatAgeWithUnit', () {
    test('returns an empty string when dob is null', () {
      expect(DateTimeUtils.formatAgeWithUnit(), '');
    });

    test('renders 歳 for a known birth date', () {
      final dob = DateTime.now().subtract(const Duration(days: 365 * 10 + 3));
      expect(DateTimeUtils.formatAgeWithUnit(dob: dob), endsWith('歳'));
    });
  });

  group('api formatters', () {
    final dt = DateTime(2025, 9, 4, 16, 41, 7);

    test('formatTime / formatDateTimeApi / formatSlashDateTimeFormat', () {
      expect(DateTimeUtils.formatTime(dt), '16:41');
      // dateTimeApiFormat is slash-separated ('yyyy/MM/dd HH:mm:ss'), the
      // same pattern as slashDateTimeSecondsFormat, so these two agree —
      // despite dateApiFormat (date only) being dash-separated.
      expect(DateTimeUtils.formatDateTimeApi(dt), '2025/09/04 16:41:07');
      expect(
        DateTimeUtils.formatSlashDateTimeFormat(dt),
        '2025/09/04 16:41:07',
      );
    });

    test('formatCustom honours an arbitrary pattern', () {
      expect(DateTimeUtils.formatCustom(dt, 'yyyy'), '2025');
    });
  });

  group('parseIso8601', () {
    test('parses a valid ISO-8601 string', () {
      expect(
        DateTimeUtils.parseIso8601('2025-09-30T13:05:00'),
        DateTime(2025, 9, 30, 13, 5),
      );
    });

    test('returns null for null, empty and malformed input', () {
      expect(DateTimeUtils.parseIso8601(null), isNull);
      expect(DateTimeUtils.parseIso8601(''), isNull);
      expect(DateTimeUtils.parseIso8601('nope'), isNull);
    });
  });

  group('day and month boundaries', () {
    test('startOfDay strips the time', () {
      expect(
        DateTimeUtils.startOfDay(DateTime(2025, 9, 30, 13, 5, 7)),
        DateTime(2025, 9, 30),
      );
    });

    test('endOfDay is the last millisecond', () {
      expect(
        DateTimeUtils.endOfDay(DateTime(2025, 9, 30, 1)),
        DateTime(2025, 9, 30, 23, 59, 59, 999),
      );
    });

    test('startOfMonth is the first instant of the month', () {
      expect(
        DateTimeUtils.startOfMonth(DateTime(2025, 9, 30, 13)),
        DateTime(2025, 9),
      );
    });

    test('endOfMonth handles a 30-day month', () {
      expect(
        DateTimeUtils.endOfMonth(DateTime(2025, 9, 15)),
        DateTime(2025, 9, 30, 23, 59, 59, 999, 999),
      );
    });

    test('endOfMonth handles a leap-year February', () {
      expect(
        DateTimeUtils.endOfMonth(DateTime(2024, 2, 10)),
        DateTime(2024, 2, 29, 23, 59, 59, 999, 999),
      );
    });

    test('endOfMonth rolls the year over in December', () {
      expect(
        DateTimeUtils.endOfMonth(DateTime(2025, 12, 5)),
        DateTime(2025, 12, 31, 23, 59, 59, 999, 999),
      );
    });
  });
}
