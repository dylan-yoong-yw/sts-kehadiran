const _days = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Date formats shared by the teacher and admin screens.
abstract final class DateFormats {
  /// e.g. "Wednesday, 21 October 2026".
  static String long(DateTime date) =>
      '${_days[date.weekday - 1]}, ${date.day} '
      '${_months[date.month - 1]} ${date.year}';

  /// e.g. "21 Oct".
  static String dayMonth(DateTime date) =>
      '${date.day} ${_months[date.month - 1].substring(0, 3)}';

  /// e.g. "Wed, 21 Oct".
  static String weekdayDayMonth(DateTime date) =>
      '${_days[date.weekday - 1].substring(0, 3)}, ${dayMonth(date)}';

  /// e.g. "October 2026".
  static String monthYear(DateTime date) =>
      '${_months[date.month - 1]} ${date.year}';

  /// e.g. "21 October 2026".
  static String dayMonthYear(DateTime date) =>
      '${date.day} ${_months[date.month - 1]} ${date.year}';

  /// e.g. "21 Oct 2026".
  static String short(DateTime date) => '${dayMonth(date)} ${date.year}';

  /// 12-hour time, e.g. "7:28 AM" or "12:05 PM".
  static String time(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${time.hour < 12 ? 'AM' : 'PM'}';
  }
}
