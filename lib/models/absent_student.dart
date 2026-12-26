import 'attendance_register.dart';
import 'attendance_status.dart';
import 'student.dart';

/// Shown to a teacher instead of the name of a student who has left their
/// class, whom they can no longer read (firestore.rules).
const transferredStudentName = 'Transferred student';

/// A student marked absent or late in a register, with whom to contact
/// (FR-04).
class AbsentStudent {
  const AbsentStudent({
    required this.studentId,
    required this.mark,
    this.student,
  });

  final String studentId;

  /// [AttendanceStatus.absent] or [AttendanceStatus.late].
  final AttendanceStatus mark;

  /// The student's record; null when they are no longer in the class. A
  /// teacher cannot read students of other classes, so their name shows as
  /// "Transferred student" (FR-09).
  final Student? student;

  String get name => student?.name ?? transferredStudentName;
  String get guardianName => student?.guardianName ?? '';
  String get guardianPhone => student?.guardianPhone ?? '';

  @override
  bool operator ==(Object other) =>
      other is AbsentStudent &&
      other.studentId == studentId &&
      other.mark == mark &&
      other.student == student;

  @override
  int get hashCode => Object.hash(studentId, mark, student);

  @override
  String toString() => 'AbsentStudent($studentId, ${mark.name})';
}

/// The students [register] marks absent or late, with their guardian's
/// name and phone from [students], sorted by name (ignoring case). Give
/// the class's archived students too: marked students missing from
/// [students] come last, as "Transferred student".
List<AbsentStudent> absentStudents(
  AttendanceRegister register,
  Iterable<Student> students,
) {
  final byId = {for (final s in students) s.id: s};
  final list = [
    for (final MapEntry(key: id, value: mark) in register.entries.entries)
      if (mark != AttendanceStatus.present)
        AbsentStudent(studentId: id, mark: mark, student: byId[id]),
  ];
  return list..sort((a, b) {
    if ((a.student == null) != (b.student == null)) {
      return a.student == null ? 1 : -1;
    }
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return byName != 0 ? byName : a.studentId.compareTo(b.studentId);
  });
}
