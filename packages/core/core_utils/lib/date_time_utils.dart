import 'package:intl/intl.dart';

/// DateTime utilities with Japanese date formatting support
///
/// ⚠️ IMPORTANT: This class contains HARDCODED Japanese text (年月日, 今日, 昨日, etc.)
///
/// **For production code, use [LocalizedDateTimeUtils] or [BuildContextDateTimeExtension]**
/// to support multi-language from localization files (app_ja.arb).
///
/// **Use DateTimeUtils for:**
/// - ✅ Parsing functions (parseAuto, parseSlashDate, etc.)
/// - ✅ Date checks & comparison (isToday, isSameDay, etc.)
/// - ✅ Date manipulation (startOfDay, endOfDay, etc.)
/// - ✅ Testing/demo purposes
///
/// **Use LocalizedDateTimeUtils for:**
/// - ✅ Format methods with Japanese text (formatJa*, formatBirthDate, formatAgeWithBirthDate)
/// - ✅ Production code that needs localization support
///
/// # Quick Start (Recommended for Production)
///
/// ```dart
/// // Using context extension (recommended, with caching)
/// @override
/// Widget build(BuildContext context) {
///   final formatter = context.dateFormatter;  // Cache this!
///
///   return Column(
///     children: [
///       Text(formatter.formatJaFullDate(DateTime.now())),
///       Text(formatter.formatBirthDate(birthDate)),
///     ],
///   );
/// }
/// ```
///
/// # This Class Provides Three Main Features
///
/// 1. Format DateTime → String (Japanese & standard formats) ⚠️ Hardcoded
/// 2. Parse String → DateTime (auto-detect multiple formats) ✅ Safe to use
/// 3. Date manipulation & comparison ✅ Safe to use
///
/// # Usage Examples
///
/// ## 1. Formatting DateTime to Japanese (⚠️ Use LocalizedDateTimeUtils instead!)
/// ```dart
/// final date = DateTime(2025, 9, 30, 16, 41);
///
/// // ⚠️ HARDCODED - Use context.dateFormatter.formatJaFullDate() instead
/// DateTimeUtils.formatJaFullDate(date);              // "2025年9月30日"
/// DateTimeUtils.formatJaFullDateTimeWithWeekday(date); // "2025年9月30日(火) 16:41"
///
/// // ✅ RECOMMENDED (localized):
/// context.dateFormatter.formatJaFullDate(date);
/// context.dateFormatter.formatJaShortDate(date);
/// context.dateFormatter.formatJaRelativeDate(date);
/// ```
///
/// ## 2. Birth Date & Age Formatting (⚠️ Use LocalizedDateTimeUtils instead!)
/// ```dart
/// final birthDate = DateTime(1990, 5, 30);
///
/// // ⚠️ HARDCODED - Use context.dateFormatter instead
/// DateTimeUtils.formatBirthDate(birthDate);          // "1990/5/30生"
/// DateTimeUtils.formatAgeWithBirthDate(birthDate);   // "34歳（1990/5/30生）"
///
/// // ✅ RECOMMENDED (localized):
/// context.dateFormatter.formatBirthDate(birthDate);
/// context.dateFormatter.formatAgeWithBirthDate(birthDate);
///
/// // ✅ Age calculation is safe (no Japanese text):
/// DateTimeUtils.calculateAge(birthDate);             // 34
/// ```
///
/// ## 3. Parsing Strings ✅ Safe to use directly
/// ```dart
/// // Auto-detect format (supports multiple formats)
/// DateTimeUtils.parseAuto("2025-09-30");             // DateTime
/// DateTimeUtils.parseAuto("1990/5/30");              // DateTime
/// DateTimeUtils.parseAuto("30/09/2025");             // DateTime
///
/// // Specific format parsers
/// DateTimeUtils.parseIso8601("2025-09-30T13:00:00.000Z");
/// DateTimeUtils.parseSlashDate("1990/5/30");
/// ```
///
/// ## 4. Date Checks & Comparison ✅ Safe to use directly
/// ```dart
/// DateTimeUtils.isToday(date);
/// DateTimeUtils.isYesterday(date);
/// DateTimeUtils.isSameDay(date1, date2);
/// DateTimeUtils.compareDates(date1, date2);
/// ```
///
/// ## 5. Date Manipulation ✅ Safe to use directly
/// ```dart
/// DateTimeUtils.startOfDay(date);      // 00:00:00
/// DateTimeUtils.endOfDay(date);        // 23:59:59.999
/// DateTimeUtils.startOfMonth(date);
/// DateTimeUtils.endOfMonth(date);
/// ```
///
/// ## 6. String Extension (Direct Conversion)
/// ```dart
/// // ✅ Parse String → DateTime (safe to use)
/// "2025-09-30".parseAuto();
/// "1990/5/30".parseSlashDate();
/// "30/09/2025".toDateApi();                 // "2025-09-30"
///
/// // ⚠️ Convert to Japanese format (hardcoded, avoid in production)
/// "2025-09-30".toJaFullDate();              // "2025年9月30日"
/// "2025-09-30".toJaShortDateWithWeekday();  // "9月30日(火)"
/// "1990-05-30".toAgeWithBirthDate();        // "34歳（1990/5/30生）"
/// ```
///
/// # See Also
/// - [LocalizedDateTimeUtils] - Localized version with multi-language support
/// - [BuildContextDateTimeExtension] - Extension for easy access via context
class DateTimeUtils {
  DateTimeUtils._();

  // ============================================================================
  // Format Constants
  // Use these constants for custom formatting with DateFormat
  // ============================================================================

  static const dateFormat = 'dd/MM/yyyy';
  static const dateTimeApiFormat = 'yyyy/MM/dd HH:mm:ss';
  static const dateTimeApiGMTFormat = "yyyy-MM-dd'T'HH:mm:ss.SS'+07:00'";
  static const dateApiFormat = 'yyyy-MM-dd';
  static const timeApiFormat = 'HH:mm';
  static const dateMonthYearFormat = 'dd-MM-yyyy';
  static const dateMonthYearHourMinuteFormat = 'dd-MM-yyyy HH:mm';
  static const monthFormat = 'MM/yyyy';

  // Japanese style formats (with slash)
  static const slashDateFormat = 'yyyy/MM/dd';
  static const slashDateTimeFormat = 'yyyy/MM/dd HH:mm';
  static const slashDateTimeSecondsFormat = 'yyyy/MM/dd HH:mm:ss';

  /// List of weekdays in Japanese
  static const List<String> weekdaysJa = [
    '月', // Monday
    '火', // Tuesday
    '水', // Wednesday
    '木', // Thursday
    '金', // Friday
    '土', // Saturday
    '日', // Sunday
  ];

  // ============================================================================
  // Simple Age Format Method
  /// Format age with unit (e.g., "34歳")
  /// Example: DateTime(1990, 5, 30) -> "34歳"
  /// Use for quick age display without birth date
  /// ===========================================================================
  static String formatAgeWithUnit({DateTime? dob}) {
    if (dob == null) return '';
    final age = calculateAge(dob);
    return '$age歳';
  }

  // ============================================================================
  // Japanese Format Methods - Full Date (with Year)
  // Use when you need to display full date including year
  // ============================================================================

  /// Format: 2025年9月11日
  /// Example: DateTime(2025, 9, 11) -> "2025年9月11日"
  static String formatJaFullDate(DateTime dateTime) {
    return '${dateTime.year}年${dateTime.month}月${dateTime.day}日';
  }

  /// Format: 2025年9月11日 13:00
  /// Example: DateTime(2025, 9, 11, 13, 0) -> "2025年9月11日 13:00"
  static String formatJaFullDateTime(DateTime dateTime) {
    return '${dateTime.year}年${dateTime.month}月${dateTime.day}日 '
        '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}';
  }

  /// Format: 2025年9月30日(火)
  /// Example: DateTime(2025, 9, 30) -> "2025年9月30日(火)"
  static String formatJaFullDateWithWeekday(DateTime dateTime) {
    final weekday = weekdaysJa[dateTime.weekday - 1];
    return '${dateTime.year}年${dateTime.month}月${dateTime.day}日($weekday)';
  }

  /// Format: 2025年9月30日(火) 13:00
  /// Example: DateTime(2025, 9, 30, 13, 0) -> "2025年9月30日(火) 13:00"
  static String formatJaFullDateTimeWithWeekday(DateTime dateTime) {
    final weekday = weekdaysJa[dateTime.weekday - 1];
    return '${dateTime.year}年${dateTime.month}月${dateTime.day}日($weekday) '
        '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}';
  }

  // ============================================================================
  // Japanese Format Methods - Short Date (without Year)
  // Use for compact display within same year context
  // ============================================================================

  /// Format: 9月4日
  /// Example: DateTime(2025, 9, 4) -> "9月4日"
  static String formatJaShortDate(DateTime dateTime) {
    return '${dateTime.month}月${dateTime.day}日';
  }

  /// Format: 9月4日(木)
  /// Example: DateTime(2025, 9, 4) -> "9月4日(木)"
  static String formatJaShortDateWithWeekday(DateTime dateTime) {
    final weekday = weekdaysJa[dateTime.weekday - 1];
    return '${dateTime.month}月${dateTime.day}日($weekday)';
  }

  /// Format: 9月4日(木) 16:41
  /// Example: DateTime(2025, 9, 4, 16, 41) -> "9月4日(木) 16:41"
  static String formatJaShortDateTimeWithWeekday(DateTime dateTime) {
    final weekday = weekdaysJa[dateTime.weekday - 1];
    return '${dateTime.month}月${dateTime.day}日($weekday) '
        '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}';
  }

  // ============================================================================
  // Japanese Format Methods - Relative Date & Time
  // Use for user-friendly relative time display (今日, 昨日, 明日)
  // ============================================================================

  /// Format: 今日, 昨日, 明日, or full date
  /// Example:
  /// - today -> "今日"
  /// - yesterday -> "昨日"
  /// - tomorrow -> "明日"
  /// - other -> "2025年9月11日"
  static String formatJaRelativeDate(DateTime date) {
    if (isToday(date)) {
      return '今日';
    } else if (isYesterday(date)) {
      return '昨日';
    } else if (isTomorrow(date)) {
      return '明日';
    } else {
      return formatJaFullDate(date);
    }
  }

  /// Format: 今日 11:22, 昨日 15:30, or full date time
  /// Example:
  /// - today 11:22 -> "今日 11:22"
  /// - yesterday 15:30 -> "昨日 15:30"
  /// - tomorrow 09:00 -> "明日 09:00"
  /// - other -> "9月4日(木) 16:41"
  static String formatJaRelativeDateTime(DateTime dateTime) {
    final timeStr =
        '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}';

    if (isToday(dateTime)) {
      return '今日 $timeStr';
    } else if (isYesterday(dateTime)) {
      return '昨日 $timeStr';
    } else if (isTomorrow(dateTime)) {
      return '明日 $timeStr';
    } else {
      return formatJaShortDateTimeWithWeekday(dateTime);
    }
  }

  // ============================================================================
  // Birth Date & Age Format Methods
  // Use for user profiles, age display
  // ============================================================================

  /// Format: 1990/5/30
  /// Example: DateTime(1990, 5, 30) -> "1990/5/30"
  static String formatSlashDate(DateTime dateTime) {
    return '${dateTime.year}/${dateTime.month}/${dateTime.day}';
  }

  /// Format: 1990/5/30生
  /// Example: DateTime(1990, 5, 30) -> "1990/5/30生"
  static String formatBirthDate(DateTime birthDate) {
    return '${birthDate.year}/${birthDate.month}/${birthDate.day}生';
  }

  /// Calculate 満年齢 — completed years since [birthDate].
  ///
  /// Example: birthDate = DateTime(1990, 5, 30), now = DateTime(2024, 11, 4) -> 34
  ///
  /// The birthday must have passed in the reference year to count, which is
  /// what both 満年齢 and `dayjs().diff(date, 'year')` mean. A plain
  /// `now.year - birthDate.year` overstates by one for anyone whose birthday
  /// has not yet occurred that year — someone born 1990-12-31 is 33 on
  /// 2024-01-01, not 34.
  static int calculateAge(DateTime birthDate, {DateTime? referenceDate}) {
    final now = referenceDate ?? DateTime.now();
    var age = now.year - birthDate.year;
    final hadBirthdayThisYear =
        now.month > birthDate.month ||
        (now.month == birthDate.month && now.day >= birthDate.day);
    if (!hadBirthdayThisYear) age--;
    return age;
  }

  /// Format: 34歳（1990/5/30生）
  /// Example: DateTime(1990, 5, 30) -> "34歳（1990/5/30生）"
  static String formatAgeWithBirthDate(
    DateTime birthDate, {
    DateTime? referenceDate,
  }) {
    final age = calculateAge(birthDate, referenceDate: referenceDate);
    final birthDateStr = formatSlashDate(birthDate);
    return '$age歳（$birthDateStr生）';
  }

  // ============================================================================
  // Weekday Helper
  // Get Japanese weekday character
  // ============================================================================

  /// Get weekday in Japanese
  /// Example: DateTime(2025, 9, 30) -> "火"
  static String getWeekdayJa(DateTime date) {
    return weekdaysJa[date.weekday - 1];
  }

  // ============================================================================
  // Standard Format Methods
  // Generic formatting utilities
  // ============================================================================

  /// Format with custom pattern using intl
  /// Example: formatCustom(DateTime(2025, 9, 11, 13, 0), "yyyy/MM/dd HH:mm") -> "2025/09/11 13:00"
  static String formatCustom(DateTime dateTime, String pattern) {
    return DateFormat(pattern).format(dateTime);
  }

  /// Format time (HH:mm)
  /// Example: DateTime(2025, 9, 11, 13, 0) -> "13:00"
  static String formatTime(DateTime dateTime) {
    return DateFormat(timeApiFormat).format(dateTime);
  }

  static String formatDateTimeApi(DateTime dateTime) {
    return DateFormat(dateTimeApiFormat).format(dateTime);
  }

  static String formatSlashDateTimeFormat(DateTime dateTime) {
    return DateFormat(slashDateTimeSecondsFormat).format(dateTime);
  }

  // ============================================================================
  // Parse Methods
  // Convert String → DateTime
  // ============================================================================

  /// Parse ISO8601 string to DateTime
  /// Example: "2025-09-11T13:00:00.000Z" -> DateTime(2025, 9, 11, 13, 0)
  static DateTime? parseIso8601(String? dateTimeString) {
    if (dateTimeString == null || dateTimeString.isEmpty) {
      return null;
    }
    try {
      return DateTime.parse(dateTimeString);
    } on Exception {
      return null;
    }
  }

  /// Parse date string with format yyyy/M/d
  /// Example: "1990/5/30" -> DateTime(1990, 5, 30)
  static DateTime? parseSlashDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) {
      return null;
    }
    try {
      final parts = dateString.split('/');
      if (parts.length != 3) return null;

      final year = int.parse(parts[0]);
      final month = int.parse(parts[1]);
      final day = int.parse(parts[2]);

      // DateTime rolls an impossible date over into another one
      // (DateTime(30, 9, 2025) for "30/09/2025"): only a real yyyy/M/d date
      // is one.
      if (parts[0].length != 4) return null;
      final date = DateTime(year, month, day);
      if (date.year != year || date.month != month || date.day != day) {
        return null;
      }
      return date;
    } on Exception {
      return null;
    }
  }

  /// Auto parse datetime from any common format (standard & Japanese formats)
  /// Supports: dd/MM/yyyy, yyyy-MM-dd, yyyy/M/d, ISO8601, and more
  /// Example: "2025-09-30", "1990/5/30", "30/09/2025" all work
  static DateTime? parseAuto(String? dateString) {
    if (dateString == null || dateString.isEmpty) {
      return null;
    }

    // Try slash date format first (for Japanese dates like 1990/5/30 and 1990/05/30)
    // This handles both padded and non-padded formats
    final slashResult = parseSlashDate(dateString);
    if (slashResult != null) return slashResult;

    // ISO 8601 next: it is the only parser here that keeps a time zone
    // ("Z", "+07:00"). The DateFormat patterns below ignore it, and the
    // lenient DateFormat.parse used to match "yyyy-MM-dd" against a full
    // timestamp and drop its time.
    final iso = DateTime.tryParse(dateString);
    if (iso != null) return iso;

    // Then the common formats, each of which must match the whole input.
    const formats = [
      dateFormat,
      dateTimeApiFormat,
      dateMonthYearHourMinuteFormat,
      dateMonthYearFormat,
      slashDateTimeSecondsFormat,
      slashDateTimeFormat,
      monthFormat,
      timeApiFormat,
    ];

    for (final format in formats) {
      try {
        return DateFormat(format).parseStrict(dateString);
      } on FormatException {
        continue;
      }
    }
    return null;
  }

  // ============================================================================
  // Date Comparison & Check Methods
  // Check if date is today/yesterday/tomorrow, compare dates
  // ============================================================================

  // A DateTime parsed from an API (`...Z`) is in UTC; comparing its year,
  // month and day with the local clock put events late in the evening on the
  // wrong day for users outside UTC. All checks below compare LOCAL calendar
  // days. "Yesterday" and "tomorrow" use calendar arithmetic rather than
  // +/- 24 h, which is wrong on daylight-saving change days.

  /// Check if date is today (in the device's time zone).
  static bool isToday(DateTime date) => _isLocalDay(date, 0);

  /// Check if date is yesterday (in the device's time zone).
  static bool isYesterday(DateTime date) => _isLocalDay(date, -1);

  /// Check if date is tomorrow (in the device's time zone).
  static bool isTomorrow(DateTime date) => _isLocalDay(date, 1);

  /// Check if two dates fall on the same day (in the device's time zone).
  static bool isSameDay(DateTime date1, DateTime date2) {
    final a = date1.toLocal();
    final b = date2.toLocal();
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static bool _isLocalDay(DateTime date, int offsetDays) {
    final now = DateTime.now();
    final target = DateTime(now.year, now.month, now.day + offsetDays);
    return isSameDay(date, target);
  }

  /// Compare two dates (ignore time)
  /// Returns:
  /// - negative if date1 is before date2
  /// - 0 if same day
  /// - positive if date1 is after date2
  static int compareDates(DateTime date1, DateTime date2) {
    final d1 = startOfDay(date1);
    final d2 = startOfDay(date2);
    return d1.compareTo(d2);
  }

  // ============================================================================
  // Date Manipulation Methods
  // Get start/end of day/month
  // ============================================================================

  /// Get start of day (00:00:00)
  static DateTime startOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  /// Get end of day (23:59:59.999)
  static DateTime endOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day, 23, 59, 59, 999);
  }

  /// Get start of month
  static DateTime startOfMonth(DateTime date) {
    return DateTime(date.year, date.month);
  }

  /// Get end of month
  static DateTime endOfMonth(DateTime date) {
    final nextMonth = date.month == 12
        ? DateTime(date.year + 1)
        : DateTime(date.year, date.month + 1);
    return nextMonth.subtract(const Duration(microseconds: 1));
  }
}

// ==============================================================================
// String Extension for DateTime Parsing & Formatting
// Provides convenient methods to parse and format dates directly from strings
// ==============================================================================

extension StringToDateTimeExtension on String {
  // ============================================================================
  // Parse String → DateTime
  // Convert date strings to DateTime objects
  // ============================================================================

  /// Parse to DateTime using API date format (yyyy-MM-dd)
  DateTime get textToDate =>
      DateFormat(DateTimeUtils.dateApiFormat).parse(this);

  /// Auto parse datetime from any common format (standard & Japanese formats)
  /// Example: "2025-09-30".parseAuto(), "1990/5/30".parseAuto()
  DateTime? parseAuto() {
    return DateTimeUtils.parseAuto(this);
  }

  /// Parse ISO8601 string
  /// Example: "2025-09-30T13:00:00.000Z".parseIso8601()
  DateTime? parseIso8601() {
    return DateTimeUtils.parseIso8601(this);
  }

  /// Parse slash date format (yyyy/M/d)
  /// Example: "1990/5/30".parseSlashDate()
  DateTime? parseSlashDate() {
    return DateTimeUtils.parseSlashDate(this);
  }

  // ============================================================================
  // String → String Direct Converters
  // Convert date strings between formats without creating DateTime objects
  // Most commonly used methods - very convenient!
  // ============================================================================

  /// Auto parse then format with specified output format
  /// Example: "2025-09-30".parseAndFormat(format: 'dd/MM/yyyy') -> "30/09/2025"
  String parseAndFormat({String format = DateTimeUtils.dateMonthYearFormat}) {
    try {
      final dateFormatted = parseAuto();
      if (dateFormatted == null) return '';
      return DateFormat(format).format(dateFormatted);
    } on Exception catch (_) {
      return '';
    }
  }

  // ============================================================================
  // Quick Converters to Japanese Formats
  // One-line conversion from any date string to Japanese format
  // ============================================================================

  /// Convert to: 2025年9月30日
  /// Example: "2025-09-30".toJaFullDate() -> "2025年9月30日"
  String toJaFullDate() {
    final date = parseAuto();
    return date != null ? DateTimeUtils.formatJaFullDate(date) : '';
  }

  /// Convert to: 2025年9月30日(火)
  /// Example: "2025-09-30".toJaFullDateWithWeekday() -> "2025年9月30日(火)"
  String toJaFullDateWithWeekday() {
    final date = parseAuto();
    return date != null ? DateTimeUtils.formatJaFullDateWithWeekday(date) : '';
  }

  /// Convert to: 9月30日
  /// Example: "2025-09-30".toJaShortDate() -> "9月30日"
  String toJaShortDate() {
    final date = parseAuto();
    return date != null ? DateTimeUtils.formatJaShortDate(date) : '';
  }

  /// Convert to: 9月30日(火)
  /// Example: "2025-09-30".toJaShortDateWithWeekday() -> "9月30日(火)"
  String toJaShortDateWithWeekday() {
    final date = parseAuto();
    return date != null ? DateTimeUtils.formatJaShortDateWithWeekday(date) : '';
  }

  /// Convert to: 今日, 昨日, 明日, or 2025年9月30日
  /// Example: (if today) "2025-09-30".toJaRelativeDate() -> "今日"
  String toJaRelativeDate() {
    final date = parseAuto();
    return date != null ? DateTimeUtils.formatJaRelativeDate(date) : '';
  }

  // ============================================================================
  // Quick Converters to Standard Formats
  // One-line conversion between standard date formats
  // ============================================================================

  /// Convert to: 1990/5/30
  /// Example: "1990-05-30".toSlashDate() -> "1990/5/30"
  String toSlashDate() {
    final date = parseAuto();
    return date != null ? DateTimeUtils.formatSlashDate(date) : '';
  }

  /// Convert to: 1990/5/30生
  /// Example: "1990-05-30".toBirthDate() -> "1990/5/30生"
  String toBirthDate() {
    final date = parseAuto();
    return date != null ? DateTimeUtils.formatBirthDate(date) : '';
  }

  /// Convert to: 34歳（1990/5/30生）
  /// Example: "1990-05-30".toAgeWithBirthDate() -> "34歳（1990/5/30生）"
  String toAgeWithBirthDate() {
    final date = parseAuto();
    return date != null ? DateTimeUtils.formatAgeWithBirthDate(date) : '';
  }

  /// Convert to API format: yyyy-MM-dd
  /// Example: "30/09/2025".toDateApi() -> "2025-09-30"
  String toDateApi() {
    final date = parseAuto();
    return date != null
        ? DateFormat(DateTimeUtils.dateApiFormat).format(date)
        : '';
  }

  /// Convert to display format: dd/MM/yyyy
  /// Example: "2025-09-30".toTextDate() -> "30/09/2025"
  String toTextDate() {
    final date = parseAuto();
    return date != null
        ? DateFormat(DateTimeUtils.dateFormat).format(date)
        : '';
  }

  /// Convert to: dd-MM-yyyy
  /// Example: "2025-09-30".toDateMonthYear() -> "30-09-2025"
  String toDateMonthYear() {
    final date = parseAuto();
    return date != null
        ? DateFormat(DateTimeUtils.dateMonthYearFormat).format(date)
        : '';
  }
}
