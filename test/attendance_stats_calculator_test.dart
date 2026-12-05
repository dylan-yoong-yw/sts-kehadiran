import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/monthly_attendance_stats.dart';
import 'package:sts_kehadiran/services/attendance_stats_calculator.dart';

const _p = AttendanceStatus.present;
const _a = AttendanceStatus.absent;
const _l = AttendanceStatus.late;

AttendanceRegister _register(
  DateTime day,
  Map<String, AttendanceStatus> entries, {
  String classId = '5-bijak',
}) => AttendanceRegister(
  classId: classId,
  className: '5 Bijak',
  date: day,
  entries: entries,
);

final _d1 = DateTime(2026, 10, 1);
final _d2 = DateTime(2026, 10, 2);
final _d3 = DateTime(2026, 10, 5);
final _d4 = DateTime(2026, 10, 6);

/// A known test month (FR-AI-02 AC2), counted by hand:
///   s1: P P P P -> 4 attended of 4 = 100%
///   s2: A A P A -> 1 attended of 4 = 25%
///   s3: L P A A -> 2 attended of 4 = 50%
///   class: 7 attended of 12 marks = 58.33%
final _october = [
  _register(_d1, {'s1': _p, 's2': _a, 's3': _l}),
  _register(_d2, {'s1': _p, 's2': _a, 's3': _p}),
  _register(_d3, {'s1': _p, 's2': _p, 's3': _a}),
  _register(_d4, {'s1': _p, 's2': _a, 's3': _a}),
];

MonthlyAttendanceStats _compute(
  Iterable<AttendanceRegister> registers, {
  DateTime? month,
  Iterable<AttendanceRegister> previousMonth = const [],
}) => AttendanceStatsCalculator.compute(
  classId: '5-bijak',
  className: '5 Bijak',
  month: month ?? DateTime(2026, 10, 15),
  registers: registers,
  previousMonth: previousMonth,
);

void main() {
  group('AttendanceStatsCalculator (FR-AI-02)', () {
    test('AC2: counts match a hand count of a known month', () {
      final stats = _compute(_october);

      expect(stats.month, DateTime(2026, 10));
      expect(stats.schoolDays, 4);
      expect(stats.students, const [
        StudentMonthStats(studentId: 's1', present: 4),
        StudentMonthStats(studentId: 's2', present: 1, absent: 3),
        StudentMonthStats(studentId: 's3', present: 1, absent: 2, late: 1),
      ]);
      expect(stats.students[0].rate, 100);
      expect(stats.students[1].rate, 25);
      expect(stats.students[2].rate, 50);
      expect(stats.classRate, closeTo(58.33, 0.01));
    });

    test('lists students below 80% and the days with most absences', () {
      final stats = _compute(_october);

      expect(stats.lowAttendance.map((s) => s.studentId), ['s2', 's3']);
      expect(stats.absencesByDate, {_d1: 1, _d2: 1, _d3: 1, _d4: 2});
      // d4 has the most; then the earliest of the tied days.
      expect(stats.topAbsenceDates(), [_d4, _d1, _d2]);
      expect(stats.topAbsenceDates(limit: 1), [_d4]);
    });

    test('counts late as attended', () {
      final stats = _compute([
        _register(_d1, {'s1': _l}),
        _register(_d2, {'s1': _l}),
      ]);

      expect(stats.students.single.rate, 100);
      expect(stats.classRate, 100);
      expect(stats.lowAttendance, isEmpty);
    });

    test('ignores registers of other classes and other months', () {
      final stats = _compute([
        ..._october,
        _register(_d1, {'x1': _a}, classId: '4-cerdik'),
        _register(DateTime(2026, 11, 2), {'s1': _a}),
        _register(DateTime(2025, 10, 1), {'s1': _a}),
      ]);

      expect(stats, _compute(_october));
    });

    test('counts a day only once if it is passed twice', () {
      final stats = _compute([
        _register(_d1, {'s1': _a}),
        _register(_d1, {'s1': _p}),
      ]);

      expect(stats.schoolDays, 1);
      expect(
        stats.students.single,
        const StudentMonthStats(studentId: 's1', present: 1),
      );
    });

    test('compares with the month before', () {
      final stats = _compute(
        _october,
        previousMonth: [
          _register(DateTime(2026, 9, 30), {'s1': _p, 's2': _p}),
          _register(DateTime(2026, 8, 31), {'s1': _a}),
        ],
      );

      expect(stats.previousClassRate, 100);
      expect(stats.changeFromPrevious, closeTo(-41.67, 0.01));
    });

    test('takes December as the month before January', () {
      final stats = _compute(
        [
          _register(DateTime(2027, 1, 4), {'s1': _p}),
        ],
        month: DateTime(2027, 1),
        previousMonth: [
          _register(DateTime(2026, 12, 1), {'s1': _p, 's2': _a}),
        ],
      );

      expect(stats.previousClassRate, 50);
      expect(stats.changeFromPrevious, 50);
    });

    test('gives no rates for a month with no registers', () {
      final stats = _compute(const []);

      expect(stats.schoolDays, 0);
      expect(stats.students, isEmpty);
      expect(stats.classRate, isNull);
      expect(stats.previousClassRate, isNull);
      expect(stats.changeFromPrevious, isNull);
      expect(stats.topAbsenceDates(), isEmpty);
    });
  });
}
