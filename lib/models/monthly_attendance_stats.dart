import 'package:flutter/foundation.dart' show listEquals, mapEquals;

import 'attendance_status.dart';

/// One student's marks over a month (FR-AI-02).
///
/// Holds the student's ID, never their name: the ID stays on the device
/// and only a code such as "S01" is sent to the AI (see
/// `StudentCodeMapper`).
class StudentMonthStats {
  const StudentMonthStats({
    required this.studentId,
    this.present = 0,
    this.absent = 0,
    this.late = 0,
  });

  final String studentId;
  final int present;
  final int absent;
  final int late;

  /// Days on which the student was marked at all.
  int get marked => present + absent + late;

  /// Percentage of marked days the student attended, where late counts as
  /// attended; null when the student was never marked.
  double? get rate => marked == 0 ? null : (present + late) * 100 / marked;

  /// These stats with one more [mark].
  StudentMonthStats add(AttendanceStatus mark) => StudentMonthStats(
    studentId: studentId,
    present: present + (mark == AttendanceStatus.present ? 1 : 0),
    absent: absent + (mark == AttendanceStatus.absent ? 1 : 0),
    late: late + (mark == AttendanceStatus.late ? 1 : 0),
  );

  @override
  bool operator ==(Object other) =>
      other is StudentMonthStats &&
      other.studentId == studentId &&
      other.present == present &&
      other.absent == absent &&
      other.late == late;

  @override
  int get hashCode => Object.hash(studentId, present, absent, late);

  @override
  String toString() =>
      'StudentMonthStats($studentId, P$present A$absent L$late)';
}

/// One class's attendance for one month, counted on the device from its
/// registers (FR-AI-02). The AI summary (FR-AI-01) and the fallback
/// statistics (FR-AI-03) are both built from this.
class MonthlyAttendanceStats {
  const MonthlyAttendanceStats({
    required this.classId,
    required this.className,
    required this.month,
    required this.schoolDays,
    this.students = const [],
    this.absencesByDate = const {},
    this.classRate,
    this.previousClassRate,
  });

  /// Students below this attendance percentage are listed for follow-up.
  static const lowAttendanceThreshold = 80.0;

  final String classId;
  final String className;

  /// The first day of the month, at local midnight.
  final DateTime month;

  /// How many registers were submitted for the class this month.
  final int schoolDays;

  /// Each marked student, sorted by student ID.
  final List<StudentMonthStats> students;

  /// How many students were absent on each school day.
  final Map<DateTime, int> absencesByDate;

  /// Percentage of all marks this month that were present or late; null
  /// when nothing was marked.
  final double? classRate;

  /// The same percentage for the month before; null when it had no marks.
  final double? previousClassRate;

  /// Change in [classRate] from the month before, in percentage points;
  /// null when either month has no marks.
  double? get changeFromPrevious {
    final now = classRate;
    final before = previousClassRate;
    return now == null || before == null ? null : now - before;
  }

  /// Students whose attendance is below [lowAttendanceThreshold].
  List<StudentMonthStats> get lowAttendance => [
    for (final student in students)
      if ((student.rate ?? 100) < lowAttendanceThreshold) student,
  ];

  /// The days with the most absences, most first (earlier day first on a
  /// tie), at most [limit] of them. Days with no absences are left out.
  List<DateTime> topAbsenceDates({int limit = 3}) {
    final days = [
      for (final entry in absencesByDate.entries)
        if (entry.value > 0) entry,
    ];
    days.sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      return byCount != 0 ? byCount : a.key.compareTo(b.key);
    });
    return [for (final entry in days.take(limit)) entry.key];
  }

  @override
  bool operator ==(Object other) =>
      other is MonthlyAttendanceStats &&
      other.classId == classId &&
      other.className == className &&
      other.month == month &&
      other.schoolDays == schoolDays &&
      listEquals(other.students, students) &&
      mapEquals(other.absencesByDate, absencesByDate) &&
      other.classRate == classRate &&
      other.previousClassRate == previousClassRate;

  @override
  int get hashCode => Object.hash(
    classId,
    className,
    month,
    schoolDays,
    Object.hashAll(students),
    Object.hashAllUnordered(
      absencesByDate.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    classRate,
    previousClassRate,
  );

  @override
  String toString() =>
      'MonthlyAttendanceStats($classId, ${month.year}-${month.month}, '
      '$schoolDays days)';
}
