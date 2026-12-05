import '../models/attendance_register.dart';
import '../models/monthly_attendance_stats.dart';
import '../models/student.dart';

/// A month's stats with every student replaced by a code such as "S01",
/// ready to send to the AI (FR-AI-02, NFR-AI-04).
class AnonymisedStats {
  const AnonymisedStats({required this.payload, required this.codeToStudentId});

  /// The data sent to the AI: class name, month, counts, rates and codes.
  /// It holds no student names, guardian details or student IDs.
  final Map<String, Object?> payload;

  /// Which student each code stands for. Kept in memory on the device
  /// only, to put the names back into the AI's reply.
  final Map<String, String> codeToStudentId;
}

/// Replaces students with codes before data is sent to the AI, and puts
/// their names back into the reply (FR-AI-02).
abstract final class StudentCodeMapper {
  /// Languages the summary can be written in (NFR-AI-06).
  static const languages = ['en', 'ms'];

  /// A student code in the AI's reply, e.g. "S07".
  static final _code = RegExp(r'\bS\d{2,}\b');

  /// [stats] with students as codes "S01", "S02"... in student-ID order,
  /// asking for a summary in [language] ("en" or "ms").
  static AnonymisedStats anonymise(
    MonthlyAttendanceStats stats, {
    required String language,
  }) {
    if (!languages.contains(language)) {
      throw ArgumentError.value(language, 'language', 'must be en or ms');
    }
    final count = stats.students.length;
    final width = count < 100 ? 2 : count.toString().length;
    final codeToStudentId = <String, String>{};
    final codeOf = <String, String>{};
    for (final (index, student) in stats.students.indexed) {
      final code = 'S${(index + 1).toString().padLeft(width, '0')}';
      codeToStudentId[code] = student.studentId;
      codeOf[student.studentId] = code;
    }

    final payload = <String, Object?>{
      'class': stats.className,
      'month': AttendanceRegister.dateKey(stats.month).substring(0, 7),
      'schoolDays': stats.schoolDays,
      'classRate': _round(stats.classRate),
      'previousClassRate': _round(stats.previousClassRate),
      'students': [
        for (final student in stats.students)
          {
            'code': codeOf[student.studentId],
            'present': student.present,
            'absent': student.absent,
            'late': student.late,
            'rate': _round(student.rate),
          },
      ],
      'lowAttendance': [
        for (final student in stats.lowAttendance) codeOf[student.studentId],
      ],
      'absencesByDate': {
        for (final MapEntry(key: day, value: absent)
            in stats.absencesByDate.entries)
          AttendanceRegister.dateKey(day): absent,
      },
      'topAbsenceDates': [
        for (final day in stats.topAbsenceDates())
          AttendanceRegister.dateKey(day),
      ],
      'language': language,
    };
    return AnonymisedStats(
      payload: payload,
      codeToStudentId: Map.unmodifiable(codeToStudentId),
    );
  }

  /// [text] from the AI with each known code replaced by the student's
  /// name, looked up in [studentsById]. Unknown codes are left as they are.
  static String restoreNames(
    String text,
    AnonymisedStats anonymised,
    Map<String, Student> studentsById,
  ) => text.replaceAllMapped(_code, (match) {
    final code = match[0]!;
    final studentId = anonymised.codeToStudentId[code];
    return studentsById[studentId]?.name ?? code;
  });

  /// [value] to one decimal place, e.g. 66.666… → 66.7.
  static double? _round(double? value) =>
      value == null ? null : (value * 10).round() / 10;
}
