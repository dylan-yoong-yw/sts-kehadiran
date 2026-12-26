import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/absent_student.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/student.dart';

const _students = [
  Student(
    id: 's1',
    name: 'zara Sofea',
    classId: 'c',
    guardianName: 'Johari bin Talib',
    guardianPhone: '+60120000001',
  ),
  Student(
    id: 's2',
    name: 'Ahmad Faiz',
    classId: 'c',
    guardianName: 'Rosli bin Hamid',
    guardianPhone: '+60120000002',
  ),
  Student(id: 's3', name: 'Bella Tiong', classId: 'c'),
  Student(
    id: 's4',
    name: 'Chong Wei Jie',
    classId: 'c',
    status: StudentStatus.archived,
  ),
];

AttendanceRegister _register(Map<String, AttendanceStatus> entries) =>
    AttendanceRegister(
      classId: 'c',
      className: 'C',
      date: DateTime(2026, 10, 21),
      entries: entries,
    );

void main() {
  test('lists absent and late students by name, ignoring case', () {
    final list = absentStudents(
      _register(const {
        's1': AttendanceStatus.absent,
        's2': AttendanceStatus.late,
        's3': AttendanceStatus.present,
        's4': AttendanceStatus.absent,
      }),
      _students,
    );
    expect(list.map((a) => a.name), [
      'Ahmad Faiz',
      'Chong Wei Jie',
      'zara Sofea',
    ]);
    expect(list.map((a) => a.mark), [
      AttendanceStatus.late,
      AttendanceStatus.absent,
      AttendanceStatus.absent,
    ]);
  });

  test('gives the guardian name and phone to contact', () {
    final [first] = absentStudents(
      _register(const {'s2': AttendanceStatus.absent}),
      _students,
    );
    expect(first.studentId, 's2');
    expect(first.guardianName, 'Rosli bin Hamid');
    expect(first.guardianPhone, '+60120000002');
  });

  test('students not found come last as "Transferred student"', () {
    final list = absentStudents(
      _register(const {
        'gone': AttendanceStatus.absent,
        's1': AttendanceStatus.absent,
      }),
      _students,
    );
    expect(list.map((a) => a.name), ['zara Sofea', 'Transferred student']);
    expect(list.last.student, isNull);
    expect(list.last.guardianPhone, '');
  });

  test('empty when everyone is present', () {
    expect(
      absentStudents(
        _register(const {'s1': AttendanceStatus.present}),
        _students,
      ),
      isEmpty,
    );
  });
}
