import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/services/attendance_service.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/school_admin_service.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';

import '../fakes/fake_attendance_service.dart';
import '../fakes/fake_class_service.dart';
import '../fakes/fake_school_admin_service.dart';
import '../fakes/fake_teacher_service.dart';

/// Loads Roboto so text has real widths, as on a phone; without it, test
/// glyphs are squares and overflow checks mean little.
Future<void> loadTestFont() async {
  final font = FontLoader('Roboto');
  font.addFont(
    File('test/fixtures/fonts/Roboto-Regular.ttf')
        .readAsBytes()
        .then(ByteData.sublistView),
  );
  await font.load();
}

/// [home] with the attendance and class services it reads, and the
/// teacher and school admin services when given.
Widget adminScreenApp(
  Widget home, {
  required AttendanceService attendance,
  required ClassService classes,
  TeacherService? teachers,
  SchoolAdminService? schoolAdmin,
}) => MultiProvider(
  providers: [
    Provider<AttendanceService>.value(value: attendance),
    Provider<ClassService>.value(value: classes),
    if (teachers != null) Provider<TeacherService>.value(value: teachers),
    if (schoolAdmin != null)
      Provider<SchoolAdminService>.value(value: schoolAdmin),
  ],
  child: MaterialApp(theme: AppTheme.light(), home: home),
);

/// Wednesday 21 October 2026, the day in the designs, at 10 AM.
final testNow = DateTime(2026, 10, 21, 10);
final testDay = DateTime(2026, 10, 21);
const testAdminUid = 'admin-1';

/// Classes like those in design 9_attendanceAdmin2.
const testClasses = [
  SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 't1'),
  SchoolClass(id: '5-mesra', name: '5 Mesra', teacherId: 't2'),
  SchoolClass(id: '5-jujur', name: '5 Jujur', teacherId: 't3'),
  SchoolClass(id: '5-setia', name: '5 Setia', teacherId: 't4'),
  SchoolClass(id: '1-amanah', name: '1 Amanah'),
];

/// 5 Bijak's students, as in design 9_attendanceAdmin3.
const testStudents = [
  Student(id: 's1', name: 'Muhammad Hafiz bin Abdullah', classId: '5-bijak'),
  Student(id: 's2', name: 'Tan Mei Ling', classId: '5-bijak'),
  Student(id: 's3', name: 'Alvin Jong', classId: '5-bijak'),
  Student(id: 's4', name: 'Ivy Tiong', classId: '5-bijak'),
  Student(id: 's5', name: 'Rachel Chai', classId: '5-bijak'),
];

/// A register for [classId] on [testDay] (or [date]).
AttendanceRegister testRegister(
  String classId, {
  String? className,
  DateTime? date,
  Map<String, AttendanceStatus>? entries,
  int hour = 7,
  int minute = 28,
  bool processed = false,
}) {
  final day = date ?? testDay;
  final register = AttendanceRegister(
    classId: classId,
    className:
        className ??
        testClasses
            .firstWhere(
              (c) => c.id == classId,
              orElse: () => SchoolClass(id: classId, name: classId),
            )
            .name,
    date: day,
    teacherId: 't1',
    entries: entries ?? const {},
    submittedAt: DateTime(day.year, day.month, day.day, hour, minute),
  );
  return processed
      ? register.markedProcessed(
          by: 'someone',
          at: DateTime(day.year, day.month, day.day, 9, 42),
        )
      : register;
}

/// 5 Bijak's register: three present, one absent, one late.
final bijakRegister = testRegister(
  '5-bijak',
  entries: const {
    's1': AttendanceStatus.late,
    's2': AttendanceStatus.absent,
    's3': AttendanceStatus.present,
    's4': AttendanceStatus.present,
    's5': AttendanceStatus.present,
  },
);

FakeAttendanceService fakeAttendance([
  Iterable<AttendanceRegister>? registers,
]) => FakeAttendanceService(
  registers: registers ?? [bijakRegister],
  now: () => testNow,
);

FakeClassService fakeClasses() =>
    FakeClassService(classes: testClasses, students: testStudents);

/// The admin's class and student changes, as [testAdminUid], over the
/// classes and students of [classes]. Deleting checks the registers of
/// [attendance] (none by default) and changes [teachers].
FakeSchoolAdminService fakeSchoolAdmin(
  InMemoryClassService classes, {
  InMemoryAttendanceService? attendance,
  InMemoryTeacherService? teachers,
}) => FakeSchoolAdminService(
  classes: classes,
  attendance: attendance ?? fakeAttendance(const []),
  teachers: teachers ?? FakeTeacherService(classes: classes),
  currentUid: () => testAdminUid,
  now: () => testNow,
);
