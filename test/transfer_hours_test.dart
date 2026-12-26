import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/transfer_hours.dart';

/// The instant it is this time in Malaysia (UTC+8), whatever the time zone
/// of the computer running the test.
DateTime _malaysia(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 10, day, hour - 8, minute);

// When a student can be transferred (FR-09). 19 October 2026 is a Monday.
void main() {
  test('Monday to Friday: refused before 2:30 PM, allowed from 2:30 PM', () {
    for (var day = 19; day <= 23; day++) {
      for (final (hour, minute, allowed) in [
        (0, 0, false),
        (7, 30, false),
        (14, 29, false),
        (14, 30, true),
        (23, 59, true),
      ]) {
        expect(
          isTransferAllowedAt(_malaysia(day, hour, minute)),
          allowed,
          reason: '$day October at $hour:$minute',
        );
      }
    }
  });

  test('Saturday and Sunday: allowed at any time', () {
    for (final day in [24, 25]) {
      for (final (hour, minute) in [(0, 0), (9, 0), (14, 29), (23, 59)]) {
        expect(
          isTransferAllowedAt(_malaysia(day, hour, minute)),
          isTrue,
          reason: '$day October at $hour:$minute',
        );
      }
    }
  });

  test('goes by Malaysia time, not the time in the given time zone', () {
    // 6:29 AM and 6:30 AM on Wednesday in UTC.
    expect(isTransferAllowedAt(DateTime.utc(2026, 10, 21, 6, 29)), isFalse);
    expect(isTransferAllowedAt(DateTime.utc(2026, 10, 21, 6, 30)), isTrue);
    // Still Sunday evening in UTC, already Monday morning in Malaysia.
    expect(isTransferAllowedAt(DateTime.utc(2026, 10, 25, 20)), isFalse);
    // The same instant as a local time gives the same answer.
    expect(
      isTransferAllowedAt(DateTime.utc(2026, 10, 21, 6, 30).toLocal()),
      isTrue,
    );
  });

  test('the message names the cut-off time', () {
    expect(
      transferHoursMessage,
      'Transfers can be made after school hours (from 2:30 PM), '
      "so today's attendance is not affected.",
    );
  });
}
