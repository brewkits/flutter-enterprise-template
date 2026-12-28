// ignore_for_file: avoid_dynamic_calls
// common_widget/calendar/custom_calendar_picker.dart

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/date_time_utils.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/bottom_sheet/base_bottom_sheet.dart';
import 'package:flutter_base_ui/components/button/app_buttons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

/// Custom calendar picker widget that matches the design in calendar.png
/// Uses BaseBottomSheet and follows app design system
class CustomCalendarPicker extends StatefulWidget {
  /// Dates from [firstDate] to [lastDate] (days, inclusive) can be picked;
  /// by default a year either side of today ([defaultRange]). An
  /// [initialDateTime] outside them starts on the nearest allowed day.
  CustomCalendarPicker({
    required DateTime initialDateTime,
    Key? key,
    void Function(DateTime)? onConfirm,
    DateTime? firstDate,
    DateTime? lastDate,
  }) : this._(
         initialDateTime,
         firstDate ?? defaultRange(DateTime.now()).$1,
         lastDate ?? defaultRange(DateTime.now()).$2,
         onConfirm,
         key,
       );

  CustomCalendarPicker._(
    DateTime initial,
    DateTime first,
    DateTime last,
    this.onConfirm,
    Key? key,
  ) : firstDate = _day(first),
      lastDate = _day(last),
      initialDateTime = _clamp(initial, _day(first), _day(last)),
      dateTimeNotifier = ValueNotifier<DateTime>(_clamp(initial, _day(first), _day(last))),
      super(key: key);

  /// A year either side of [now], as days. 29 February maps to 28
  /// February in a year without one: `DateTime(year, 2, 29)` would roll
  /// over into 1 March.
  static (DateTime, DateTime) defaultRange(DateTime now) =>
      (_yearsAway(now, -1), _yearsAway(now, 1));

  static DateTime _yearsAway(DateTime now, int years) {
    final year = now.year + years;
    final lastDayOfMonth = DateTime(year, now.month + 1, 0).day;
    return DateTime(year, now.month, now.day > lastDayOfMonth ? lastDayOfMonth : now.day);
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// [date] moved into [first]..[last] (days), keeping its time of day.
  static DateTime _clamp(DateTime date, DateTime first, DateTime last) {
    final day = _day(date);
    final target = day.isBefore(first) ? first : (day.isAfter(last) ? last : day);
    return DateTime(target.year, target.month, target.day, date.hour, date.minute);
  }

  final DateTime firstDate;
  final DateTime lastDate;
  final DateTime initialDateTime;
  final ValueNotifier<DateTime> dateTimeNotifier;
  final void Function(DateTime)? onConfirm;

  @override
  State<CustomCalendarPicker> createState() => _CustomCalendarPickerState();

  /// Shows the custom calendar picker in a bottom sheet
  static Future<DateTime?> show(
    BuildContext context, {
    required DateTime initialDateTime,
    DateTime? firstDate,
    DateTime? lastDate,
  }) async {
    DateTime? selectedDateTime;

    final picker = CustomCalendarPicker(
      initialDateTime: initialDateTime,
      firstDate: firstDate,
      lastDate: lastDate,
      onConfirm: (dt) {
        selectedDateTime = dt;
      },
    );

    await showBaseBottomSheet<DateTime>(
      context: context,
      sheetType: BaseBottomSheetType.nonDismissible,
      contentPadding: EdgeInsets.zero,
      customHeader: _CalendarPickerHeader(
        dateTimeNotifier: picker.dateTimeNotifier,
      ),
      bottomAction: SizedBox(
        width: double.infinity,
        child: PrimaryButton(
          text: language.confirm,
          onPressed: () {
            picker.onConfirm?.call(picker.dateTimeNotifier.value);
            Navigator.of(context).pop();
          },
        ),
      ),
      child: picker,
    );

    return selectedDateTime;
  }
}

class _CustomCalendarPickerState extends State<CustomCalendarPicker> {
  late DateTime _selectedDateTime;
  late DateTime _displayMonth;
  late FixedExtentScrollController _hourController;
  late FixedExtentScrollController _minuteController;

  DateTime get _minDate => widget.firstDate;
  DateTime get _maxDate => widget.lastDate;

  @override
  void initState() {
    super.initState();
    _selectedDateTime = widget.initialDateTime;
    _displayMonth = DateTime(_selectedDateTime.year, _selectedDateTime.month);
    _hourController = FixedExtentScrollController(
      initialItem: _selectedDateTime.hour,
    );
    _minuteController = FixedExtentScrollController(
      initialItem: _selectedDateTime.minute,
    );
  }

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  void _previousMonth() {
    final newMonth = DateTime(_displayMonth.year, _displayMonth.month - 1);
    // Check if the new month is within the allowed range
    if (newMonth.isAfter(_minDate) || _isSameMonth(newMonth, _minDate)) {
      setState(() {
        _displayMonth = newMonth;
      });
    }
  }

  void _nextMonth() {
    final newMonth = DateTime(_displayMonth.year, _displayMonth.month + 1);
    // Check if the new month is within the allowed range
    if (newMonth.isBefore(_maxDate) || _isSameMonth(newMonth, _maxDate)) {
      setState(() {
        _displayMonth = newMonth;
      });
    }
  }

  void _showMonthYearPicker() {
    // Calculate available years
    final years = <int>[];
    for (var year = _minDate.year; year <= _maxDate.year; year++) {
      years.add(year);
    }

    // Find initial indices
    final initialYearIndex = years.indexOf(_displayMonth.year);
    final initialMonthIndex = _displayMonth.month - 1;

    var selectedYear = _displayMonth.year;
    var selectedMonth = _displayMonth.month;

    showCupertinoModalPopup<void>(
      context: context,
      builder: (context) {
        return Container(
          height: 200.hs,
          color: CupertinoColors.systemBackground.resolveFrom(context),
          child: Column(
            children: [
              // Header with Done button
              Container(
                height: 40.hs,
                decoration: BoxDecoration(
                  color: CupertinoColors.systemBackground.resolveFrom(context),
                  border: Border(
                    bottom: BorderSide(
                      color: CupertinoColors.separator.resolveFrom(context),
                      width: 0.5,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    CupertinoButton(
                      padding: EdgeInsets.symmetric(horizontal: 16.ws),
                      onPressed: () {
                        setState(() {
                          // The wheels offer every month of the first and
                          // last year; stay where there are days to pick.
                          final month = CustomCalendarPicker._clamp(
                            DateTime(selectedYear, selectedMonth, 15),
                            _minDate,
                            _maxDate,
                          );
                          _displayMonth = DateTime(month.year, month.month);
                        });
                        Navigator.of(context).pop();
                      },
                      child: Text(language.confirm, style: textHeadingH3.bold),
                    ),
                  ],
                ),
              ),
              // Picker
              Expanded(
                child: Row(
                  children: [
                    // Year picker
                    Expanded(
                      child: CupertinoPicker(
                        scrollController: FixedExtentScrollController(
                          initialItem: initialYearIndex >= 0
                              ? initialYearIndex
                              : 0,
                        ),
                        itemExtent: 32.hs,
                        onSelectedItemChanged: (index) {
                          selectedYear = years[index];
                        },
                        children: years.map((year) {
                          return Center(
                            child: Text(
                              '$year${language.dateYear}',
                              style: textContentTitle,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    // Month picker
                    Expanded(
                      child: CupertinoPicker(
                        scrollController: FixedExtentScrollController(
                          initialItem: initialMonthIndex,
                        ),
                        itemExtent: 32.hs,
                        onSelectedItemChanged: (index) {
                          selectedMonth = index + 1;
                        },
                        children: List.generate(12, (index) {
                          return Center(
                            child: Text(
                              '${index + 1}${language.dateMonth}',
                              style: textContentTitle,
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  bool _isSameMonth(DateTime date1, DateTime date2) {
    return date1.year == date2.year && date1.month == date2.month;
  }

  bool _canNavigateToPreviousMonth() {
    final newMonth = DateTime(_displayMonth.year, _displayMonth.month - 1);
    return newMonth.isAfter(_minDate) || _isSameMonth(newMonth, _minDate);
  }

  bool _canNavigateToNextMonth() {
    final newMonth = DateTime(_displayMonth.year, _displayMonth.month + 1);
    return newMonth.isBefore(_maxDate) || _isSameMonth(newMonth, _maxDate);
  }

  String _getMonthYearText() {
    return '${_displayMonth.year}${language.dateYear}${_displayMonth.month}${language.dateMonth}';
  }

  void _selectDate(int day) {
    final newDate = DateTime(
      _displayMonth.year,
      _displayMonth.month,
      day,
      _selectedDateTime.hour,
      _selectedDateTime.minute,
    );

    // Check if the selected date is within allowed range
    if (_isDateInRange(newDate)) {
      setState(() {
        _selectedDateTime = newDate;
        widget.dateTimeNotifier.value = _selectedDateTime;
      });
    }
  }

  bool _isDateInRange(DateTime date) {
    final dateOnly = DateTime(date.year, date.month, date.day);
    final minDateOnly = DateTime(_minDate.year, _minDate.month, _minDate.day);
    final maxDateOnly = DateTime(_maxDate.year, _maxDate.month, _maxDate.day);

    return (dateOnly.isAfter(minDateOnly) ||
            dateOnly.isAtSameMomentAs(minDateOnly)) &&
        (dateOnly.isBefore(maxDateOnly) ||
            dateOnly.isAtSameMomentAs(maxDateOnly));
  }

  void _updateTime() {
    setState(() {
      _selectedDateTime = DateTime(
        _selectedDateTime.year,
        _selectedDateTime.month,
        _selectedDateTime.day,
        _hourController.selectedItem,
        _minuteController.selectedItem,
      );
      widget.dateTimeNotifier.value = _selectedDateTime;
    });
  }

  List<int> _getDaysInMonth() {
    final lastDay = DateTime(_displayMonth.year, _displayMonth.month + 1, 0);
    return List.generate(lastDay.day, (index) => index + 1);
  }

  int _getFirstDayWeekday() {
    final firstDay = DateTime(_displayMonth.year, _displayMonth.month);
    return firstDay.weekday % 7;
  }

  @override
  Widget build(BuildContext context) {
    final rightToLeft = Directionality.of(context) == TextDirection.rtl;
    final theme = context.theme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: 12.hs),

        // Month/Year selector - iOS style (left-aligned with chevrons on right)
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.ws),
          child: Row(
            children: [
              // Takes the room the chevrons leave, so a long month name
              // (large text, some locales) is cut off instead of overflowing.
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: _showMonthYearPicker,
                    child: Text(
                      _getMonthYearText(),
                      style: textHeadlineRegular.primaryColor,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              // Previous month button
              CupertinoButton(
                padding: EdgeInsets.symmetric(horizontal: 8.ws),
                onPressed: _canNavigateToPreviousMonth()
                    ? _previousMonth
                    : null,
                child: Icon(
                  rightToLeft ? CupertinoIcons.chevron_right : CupertinoIcons.chevron_left,
                  size: 20.ws,
                  color: _canNavigateToPreviousMonth()
                      ? theme.primaryColor
                      : theme.textDisabledTextColor,
                ),
              ),
              // Next month button
              CupertinoButton(
                padding: EdgeInsets.symmetric(horizontal: 8.ws),
                onPressed: _canNavigateToNextMonth() ? _nextMonth : null,
                child: Icon(
                  rightToLeft ? CupertinoIcons.chevron_left : CupertinoIcons.chevron_right,
                  size: 20.ws,
                  color: _canNavigateToNextMonth()
                      ? theme.primaryColor
                      : theme.textDisabledTextColor,
                ),
              ),
            ],
          ),
        ),

        SizedBox(height: 12.hs),

        // Weekday headers - iOS style (uppercase, gray)
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.ws),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children:
                [
                  language.weekdaySunday,
                  language.weekdayMonday,
                  language.weekdayTuesday,
                  language.weekdayWednesday,
                  language.weekdayThursday,
                  language.weekdayFriday,
                  language.weekdaySaturday,
                ].map((day) {
                  return SizedBox(
                    width: 44.ws,
                    child: Center(
                      child: Text(day.toUpperCase(), style: textContentBody),
                    ),
                  );
                }).toList(),
          ),
        ),

        SizedBox(height: 4.hs),

        // Calendar grid
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.ws),
          child: _buildCalendarGrid(theme),
        ),

        SizedBox(height: 12.hs),

        Divider(color: theme.utilityUiBorderColor, thickness: 0.5, height: 0.5),

        SizedBox(height: 12.hs),

        // Time section - iOS style
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.ws),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              language.time,
              style: textHeadlineRegular.textPrimaryTextColor,
            ),
          ),
        ),

        SizedBox(height: 8.hs),

        // Time picker section
        SizedBox(
          height: 170.hs,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Hour picker
              SizedBox(
                width: 70.ws,
                child: CupertinoPicker(
                  scrollController: _hourController,
                  itemExtent: 34.hs,
                  onSelectedItemChanged: (index) => _updateTime(),
                  children: List.generate(24, (index) {
                    return Center(
                      child: Text(
                        index.toString().padLeft(2, '0'),
                        style: textHeadingH2.normal,
                      ),
                    );
                  }),
                ),
              ),
              // Minute picker
              SizedBox(
                width: 70.ws,
                child: CupertinoPicker(
                  scrollController: _minuteController,
                  itemExtent: 34.hs,
                  onSelectedItemChanged: (index) => _updateTime(),
                  children: List.generate(60, (index) {
                    return Center(
                      child: Text(
                        index.toString().padLeft(2, '0'),
                        style: textHeadingH2.normal,
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),

        SizedBox(height: 12.hs),
      ],
    );
  }

  Widget _buildCalendarGrid(dynamic theme) {
    final days = _getDaysInMonth();
    final firstDayWeekday = _getFirstDayWeekday();

    // Always render 6 rows for consistent height
    const maxRows = 6;

    return Column(
      children: List.generate(maxRows, (rowIndex) {
        return Padding(
          padding: EdgeInsets.only(bottom: 0.hs),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(7, (colIndex) {
              final cellIndex = rowIndex * 7 + colIndex;
              final dayIndex = cellIndex - firstDayWeekday;

              if (dayIndex < 0 || dayIndex >= days.length) {
                return SizedBox(width: 44.ws, height: 40.hs);
              }

              final day = days[dayIndex];
              final currentDate = DateTime(
                _displayMonth.year,
                _displayMonth.month,
                day,
              );
              final isSelected =
                  _selectedDateTime.year == _displayMonth.year &&
                  _selectedDateTime.month == _displayMonth.month &&
                  _selectedDateTime.day == day;
              final isInRange = _isDateInRange(currentDate);

              // Calculate text style based on state
              final dayTextStyle = isSelected
                  ? textContentTitle.semibold.copyWith(color: context.theme.onPrimaryColor)
                  : isInRange
                  ? textContentTitle.textPrimaryTextColor
                  : textContentTitle.textDisabledTextColor;

              return CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: isInRange ? () => _selectDate(day) : null,
                child: Container(
                  width: 40.ws,
                  height: 40.hs,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? theme.primaryColor as Color
                        : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(day.toString(), style: dayTextStyle),
                  ),
                ),
              );
            }),
          ),
        );
      }),
    );
  }
}

/// Custom header for calendar picker with dynamic date/time display and close button
class _CalendarPickerHeader extends StatelessWidget {
  const _CalendarPickerHeader({required this.dateTimeNotifier});
  final ValueNotifier<DateTime> dateTimeNotifier;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final dateFormatter = context.dateFormatter;

    return Padding(
      padding: EdgeInsetsDirectional.only(
        top: 8.hs,
        start: 16.ws,
        end: 8.ws,
        bottom: 8.hs,
      ),
      child: ValueListenableBuilder<DateTime>(
        valueListenable: dateTimeNotifier,
        builder: (context, dateTime, _) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  dateFormatter.formatJaFullDateTimeWithWeekday(dateTime),
                  style: textHeadingH3.textPrimaryTextColor,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, color: theme.textPrimaryTextColor),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          );
        },
      ),
    );
  }
}
