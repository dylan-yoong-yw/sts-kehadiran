import '../models/attendance_register.dart';
import '../models/attendance_status.dart';
import '../models/monthly_attendance_stats.dart';

/// Counts a class's attendance for a month from its registers (FR-AI-02).
///
/// Runs entirely on the device, so the counts are exact and do not depend
/// on the AI: the AI only turns them into words, and the app checks the
/// AI's numbers against these (NFR-AI-05).
abstract final class AttendanceStatsCalculator {
  /// The stats of class [classId] for the month containing [month].
  ///
  /// Only [registers] of that class and month are counted, so callers may
  /// pass more. [previousMonth] gives the month before's registers, for the
  /// change from last month; it is filtered the same way.
  static MonthlyAttendanceStats compute({
    required String classId,
    required String className,
    required DateTime month,
    required Iterable<AttendanceRegister> registers,
    Iterable<AttendanceRegister> previousMonth = const [],
  }) {
    final first = DateTime(month.year, month.month);
    // DateTime normalises month 0 to December of the year before.
    final previousFirst = DateTime(first.year, first.month - 1);
    final inMonth = _registersIn(registers, classId, first);

    final byStudent = <String, StudentMonthStats>{};
    final absences = <DateTime, int>{};
    for (final register in inMonth) {
      for (final MapEntry(key: studentId, value: mark)
          in register.entries.entries) {
        byStudent[studentId] =
            (byStudent[studentId] ?? StudentMonthStats(studentId: studentId))
                .add(mark);
      }
      absences[register.date] = register.count(AttendanceStatus.absent);
    }
    final students = byStudent.values.toList()
      ..sort((a, b) => a.studentId.compareTo(b.studentId));

    return MonthlyAttendanceStats(
      classId: classId,
      className: className,
      month: first,
      schoolDays: inMonth.length,
      students: List.unmodifiable(students),
      absencesByDate: Map.unmodifiable(absences),
      classRate: _rate(inMonth),
      previousClassRate: _rate(
        _registersIn(previousMonth, classId, previousFirst),
      ),
    );
  }

  /// The registers of [classId] in the month starting [first], one per
  /// day, oldest first.
  static List<AttendanceRegister> _registersIn(
    Iterable<AttendanceRegister> registers,
    String classId,
    DateTime first,
  ) {
    // There is one register per class per day (docs/data-model.md); if a
    // caller passes the same day twice, the later one wins.
    final byDay = <DateTime, AttendanceRegister>{};
    for (final register in registers) {
      if (register.classId == classId &&
          register.date.year == first.year &&
          register.date.month == first.month) {
        byDay[register.date] = register;
      }
    }
    return byDay.values.toList()..sort((a, b) => a.date.compareTo(b.date));
  }

  /// Percentage of all marks in [registers] that are present or late;
  /// null when there are no marks.
  static double? _rate(List<AttendanceRegister> registers) {
    var attended = 0;
    var marked = 0;
    for (final register in registers) {
      attended +=
          register.count(AttendanceStatus.present) +
          register.count(AttendanceStatus.late);
      marked += register.entries.length;
    }
    return marked == 0 ? null : attended * 100 / marked;
  }
}
