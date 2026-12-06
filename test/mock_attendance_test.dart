import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/data/mock_attendance.dart';
import 'package:sts_kehadiran/models/student.dart';

/// The in-app sample students, which Student Management shows when run
/// without Firestore.
void main() {
  List<Student> rollOf(String classId) =>
      MockAttendance.students.where((s) => s.classId == classId).toList();

  List<Student> activeIn(String classId) =>
      rollOf(classId).where((s) => s.status == StudentStatus.active).toList();

  test('several classes have students spread over the alphabet', () {
    final withStudents = MockAttendance.classes
        .where((c) => activeIn(c.id).isNotEmpty)
        .toList();
    expect(withStudents.length, greaterThanOrEqualTo(5));
    for (final schoolClass in withStudents) {
      final initials = {for (final s in activeIn(schoolClass.id)) s.name[0]};
      expect(initials.length, greaterThanOrEqualTo(10), reason: schoolClass.id);
    }
  });

  test('classes differ in size and in who is in them', () {
    final assigned = MockAttendance.classes.where((c) => c.isAssigned);
    final sizes = {for (final c in assigned) activeIn(c.id).length};
    expect(sizes.length, greaterThan(1));
    final rosters = {
      for (final c in assigned)
        (activeIn(c.id).map((s) => s.name).toList()..sort()).join('|'),
    };
    expect(rosters.length, assigned.length);
  });

  test('5 Bijak has 32 active students and 2 archived', () {
    expect(activeIn('5-bijak'), hasLength(32));
    expect(
      rollOf('5-bijak').where((s) => s.status == StudentStatus.archived),
      hasLength(2),
    );
  });

  test('1 Amanah has no students yet', () {
    expect(rollOf('1-amanah'), isEmpty);
  });

  test('ids are unique and names are unique within a class', () {
    final ids = MockAttendance.students.map((s) => s.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    for (final c in MockAttendance.classes) {
      final names = rollOf(c.id).map((s) => s.name).toList();
      expect(names.toSet(), hasLength(names.length), reason: c.id);
    }
  });

  test('every student has a guardian and a sample phone number', () {
    for (final s in MockAttendance.students) {
      expect(s.guardianName, isNot(anyOf('', 'Guardian')), reason: s.id);
      expect(s.guardianPhone, matches(RegExp(r'^\+6012000\d{4}$')));
    }
  });
}
