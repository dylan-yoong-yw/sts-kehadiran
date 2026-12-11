import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/services/ai_client.dart';
import 'package:sts_kehadiran/services/summary_validator.dart';

/// Anonymised data as StudentCodeMapper builds it.
final Map<String, Object?> _payload = {
  'class': '5 Bijak',
  'month': '2026-10',
  'schoolDays': 4,
  'classRate': 58.3,
  'previousClassRate': 61.5,
  'students': [
    {'code': 'S01', 'present': 4, 'absent': 0, 'late': 0, 'rate': 100.0},
    {'code': 'S02', 'present': 1, 'absent': 3, 'late': 0, 'rate': 25.0},
    {'code': 'S03', 'present': 1, 'absent': 2, 'late': 1, 'rate': 50.0},
  ],
  'lowAttendance': ['S02', 'S03'],
  'absencesByDate': {
    '2026-10-01': 1,
    '2026-10-02': 1,
    '2026-10-05': 1,
    '2026-10-06': 2,
  },
  'topAbsenceDates': ['2026-10-06', '2026-10-01', '2026-10-02'],
  'language': 'en',
};

void main() {
  group('SummaryValidator (NFR-AI-05)', () {
    test('accepts the fake AI summaries in both languages', () {
      for (final language in ['en', 'ms']) {
        final data = {..._payload, 'language': language};
        final reply = FakeAiClient.writeSummary(data);
        expect(SummaryValidator.isValid(reply, data), isTrue, reason: reply);
      }
    });

    test('accepts the change from last month and dates in words', () {
      expect(
        SummaryValidator.isValid(
          'Attendance in 5 Bijak was 58.3%, down 3.2 points. 2 students '
          '(S02 at 25.0% and S03 at 50.0%) were below 80%. Most absences '
          'were on 6 October 2026.',
          _payload,
        ),
        isTrue,
      );
    });

    test('rejects a number the app did not give', () {
      expect(
        SummaryValidator.isValid(
          'Attendance was 58.3%, and 12 students were often late.',
          _payload,
        ),
        isFalse,
      );
    });

    test('rejects a wrong attendance rate', () {
      expect(
        SummaryValidator.isValid('Attendance was 85.3% this month.', _payload),
        isFalse,
      );
    });

    test('rejects a reply without the class attendance rate', () {
      expect(
        SummaryValidator.isValid('S02 was below 80% at 25.0%.', _payload),
        isFalse,
      );
    });

    test('ignores the digits in student codes', () {
      expect(
        SummaryValidator.isValid('Rate 58.3%. S99 and S42 noted.', _payload),
        isTrue,
      );
    });
  });
}
