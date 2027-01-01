import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/date_format.dart';

void main() {
  final date = DateTime(2026, 10, 21, 7, 28);

  test('formats dates', () {
    expect(DateFormats.long(date), 'Wednesday, 21 October 2026');
    expect(DateFormats.dayMonthYear(date), '21 October 2026');
    expect(DateFormats.short(date), '21 Oct 2026');
    expect(DateFormats.dayMonth(date), '21 Oct');
    expect(DateFormats.weekdayDayMonth(date), 'Wed, 21 Oct');
    expect(DateFormats.monthYear(date), 'October 2026');
  });

  test('formats 12-hour times', () {
    expect(DateFormats.time(date), '7:28 AM');
    expect(DateFormats.time(DateTime(2026, 1, 1, 0, 5)), '12:05 AM');
    expect(DateFormats.time(DateTime(2026, 1, 1, 12)), '12:00 PM');
    expect(DateFormats.time(DateTime(2026, 1, 1, 21, 42)), '9:42 PM');
  });
}
