import 'package:flutter/material.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:core_utils/date_time_utils.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

export 'package:core_utils/date_time_utils.dart';

// ==============================================================================
// Localized DateTime Utils
// Use this class for localized formatting that can be changed via app_ja.arb
// ==============================================================================

/// Localized version of DateTimeUtils that supports multi-language
/// All Japanese text is loaded from localization files (app_ja.arb)
///
/// ✅ **RECOMMENDED for production code** - Supports localization & i18n
///
/// # Best Practice: Use context.dateFormatter (recommended)
///
/// This is the easiest and most performant way with automatic caching:
///
/// ```dart
/// @override
/// Widget build(BuildContext context) {
///   // ✅ BEST: Cache the formatter to avoid repeated DI lookups
///   final formatter = context.dateFormatter;
///
///   return Column(
///     children: [
///       Text(formatter.formatJaFullDate(date1)),
///       Text(formatter.formatJaFullDate(date2)),
///       Text(formatter.formatBirthDate(birthDate)),
///     ],
///   );
/// }
/// ```
///
/// Performance note: The extension has built-in caching, so repeated calls to
/// `context.dateFormatter` with the same context will skip re-initialization.
///
/// # Alternative: Direct DI access
///
/// ```dart
/// // Already registered in DI (see lib/di/util.dart)
/// final dateFormatter = GetIt.instance.get<LocalizedDateTimeUtils>();
/// dateFormatter.init(context);  // Must init with context first!
/// dateFormatter.formatJaFullDate(DateTime.now());
/// ```
///
/// # Alternative: Create instance directly
///
/// ```dart
/// final utils = LocalizedDateTimeUtils(context);
/// final formattedDate = utils.formatJaFullDate(DateTime.now());
/// ```
///
/// # Available Methods (All support localization):
/// - `formatJaFullDate()`, `formatJaFullDateTime()`
/// - `formatJaShortDate()`, `formatJaShortDateWithWeekday()`
/// - `formatJaRelativeDate()`, `formatJaRelativeDateTime()`
/// - `formatBirthDate()`, `formatAgeWithBirthDate()`
///
/// # For non-localized functions (parsing, date checks, etc.)
/// Use [DateTimeUtils] directly:
/// - `DateTimeUtils.parseAuto()`
/// - `DateTimeUtils.isToday()`
/// - `DateTimeUtils.startOfDay()`
///
/// # See Also
/// - [DateTimeUtils] - Base class with parsing & date manipulation
/// - [BuildContextDateTimeExtension] - Extension for context.dateFormatter
@lazySingleton
class LocalizedDateTimeUtils {
  LocalizedDateTimeUtils();

  BuildContext? _context;
  AppLocalizations? _l10n;

  /// Initialize with context (for DI usage)
  void init(BuildContext context) {
    _context = context;
    _l10n = AppLocalizations.of(context);
  }

  /// Get localization instance (will throw if not initialized)
  AppLocalizations get _loc {
    if (_l10n == null) {
      throw StateError(
        'LocalizedDateTimeUtils not initialized. '
        'Call init(context) first or pass context in constructor.',
      );
    }
    return _l10n!;
  }

  // ============================================================================
  // Localized Japanese Format Methods - Full Date (with Year)
  // ============================================================================

  /// Format: 2025年9月11日
  String formatJaFullDate(DateTime dateTime) {
    return '${dateTime.year}${_loc.dateYear}'
        '${dateTime.month}${_loc.dateMonth}'
        '${dateTime.day}${_loc.dateDay}';
  }

  /// Format: 2025年9月11日 13:00
  String formatJaFullDateTime(DateTime dateTime) {
    return '${dateTime.year}${_loc.dateYear}'
        '${dateTime.month}${_loc.dateMonth}'
        '${dateTime.day}${_loc.dateDay} '
        '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}';
  }

  /// Format: 2025年9月30日(火)
  String formatJaFullDateWithWeekday(DateTime dateTime) {
    final weekday = _getWeekdayJa(dateTime);
    return '${dateTime.year}${_loc.dateYear}'
        '${dateTime.month}${_loc.dateMonth}'
        '${dateTime.day}${_loc.dateDay}($weekday)';
  }

  /// Format: 2025年9月30日(火) 13:00
  String formatJaFullDateTimeWithWeekday(DateTime dateTime) {
    final weekday = _getWeekdayJa(dateTime);
    return '${dateTime.year}${_loc.dateYear}'
        '${dateTime.month}${_loc.dateMonth}'
        '${dateTime.day}${_loc.dateDay}($weekday) '
        '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}';
  }

  // ============================================================================
  // Localized Japanese Format Methods - Short Date (without Year)
  // ============================================================================

  /// Format: 9月4日
  String formatJaShortDate(DateTime dateTime) {
    return '${dateTime.month}${_loc.dateMonth}'
        '${dateTime.day}${_loc.dateDay}';
  }

  /// Format: 9月4日(木)
  String formatJaShortDateWithWeekday(DateTime dateTime) {
    final weekday = _getWeekdayJa(dateTime);
    return '${dateTime.month}${_loc.dateMonth}'
        '${dateTime.day}${_loc.dateDay}($weekday)';
  }

  /// Format: 9月4日(木) 16:41
  String formatJaShortDateTimeWithWeekday(DateTime dateTime) {
    final weekday = _getWeekdayJa(dateTime);
    return '${dateTime.month}${_loc.dateMonth}'
        '${dateTime.day}${_loc.dateDay}($weekday) '
        '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}';
  }

  // ============================================================================
  // Localized Japanese Format Methods - Relative Date & Time
  // ============================================================================

  /// Format: 今日, 昨日, 明日, or full date
  String formatJaRelativeDate(DateTime date) {
    if (DateTimeUtils.isToday(date)) {
      return _loc.relativeToday;
    } else if (DateTimeUtils.isYesterday(date)) {
      return _loc.relativeYesterday;
    } else if (DateTimeUtils.isTomorrow(date)) {
      return _loc.relativeTomorrow;
    } else {
      return formatJaFullDate(date);
    }
  }

  /// Format: 今日11:22, 昨日15:30, or full date time
  String formatJaRelativeDateTime(DateTime dateTime) {
    final timeStr =
        '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}';

    if (DateTimeUtils.isToday(dateTime)) {
      return '${_loc.relativeToday} $timeStr';
    } else if (DateTimeUtils.isYesterday(dateTime)) {
      return '${_loc.relativeYesterday} $timeStr';
    } else if (DateTimeUtils.isTomorrow(dateTime)) {
      return '${_loc.relativeTomorrow} $timeStr';
    } else {
      return formatJaShortDateTimeWithWeekday(dateTime);
    }
  }

  /// Format: 今日11:22 or full date time
  String formatJaRelativeDateTimeOnlyToday(DateTime dateTime) {
    final timeStr =
        '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}';

    if (DateTimeUtils.isToday(dateTime)) {
      return '${_loc.relativeToday} $timeStr';
    } else {
      return formatJaShortDateTimeWithWeekday(dateTime);
    }
  }

  // ============================================================================
  // Localized Birth Date & Age Format Methods
  // ============================================================================

  /// Format: 1990/5/30生
  String formatBirthDate(DateTime birthDate) {
    return '${birthDate.year}/${birthDate.month}/${birthDate.day}'
        '${_loc.birthDateSuffix}';
  }

  /// Format: 34歳（1990/5/30生）
  String formatAgeWithBirthDate(DateTime birthDate, {DateTime? referenceDate}) {
    final age = DateTimeUtils.calculateAge(
      birthDate,
      referenceDate: referenceDate,
    );
    final birthDateStr = DateTimeUtils.formatSlashDate(birthDate);
    return '$age${_loc.ageYearsOld}（$birthDateStr${_loc.birthDateSuffix}）';
  }

  // ============================================================================
  // Helper Methods
  // ============================================================================

  /// Get weekday in Japanese from localization
  String _getWeekdayJa(DateTime date) {
    switch (date.weekday) {
      case 1:
        return _loc.weekdayMonday;
      case 2:
        return _loc.weekdayTuesday;
      case 3:
        return _loc.weekdayWednesday;
      case 4:
        return _loc.weekdayThursday;
      case 5:
        return _loc.weekdayFriday;
      case 6:
        return _loc.weekdaySaturday;
      case 7:
        return _loc.weekdaySunday;
      default:
        return '';
    }
  }

  /// Get weekday in Japanese (public method)
  String getWeekdayJa(DateTime date) => _getWeekdayJa(date);
}

// ==============================================================================
// Extension for easy access to LocalizedDateTimeUtils via DI
// ==============================================================================

extension BuildContextDateTimeExtension on BuildContext {
  /// Get LocalizedDateTimeUtils instance from DI and initialize with current context
  /// Usage: context.dateFormatter.formatJaFullDate(DateTime.now())
  LocalizedDateTimeUtils get dateFormatter {
    final formatter = GetIt.instance.get<LocalizedDateTimeUtils>();
    // Only init if not yet initialized or context changed
    if (formatter._l10n == null || formatter._context != this) {
      formatter.init(this);
    }
    return formatter;
  }
}
