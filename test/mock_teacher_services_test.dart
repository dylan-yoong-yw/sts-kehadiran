import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/data/mock_attendance.dart';
import 'package:sts_kehadiran/models/admin_agenda.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/services/admin_agenda_service.dart';
import 'package:sts_kehadiran/services/attendance_service.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/my_classes_service.dart';
import 'package:sts_kehadiran/services/register_service.dart';
import 'package:sts_kehadiran/services/student_service.dart';
import 'package:sts_kehadiran/services/teacher_exceptions.dart';

import 'fakes/fake_auth_service.dart';
import 'helpers/test_app.dart';

final _now = DateTime(2026, 10, 21, 10);
final _today = DateTime(2026, 10, 21);

/// Every active sample student of [classId], marked present, except the
/// first, who is absent.
Map<String, AttendanceStatus> _marks(String classId) {
  final roll = MockAttendance.students
      .where((s) => s.classId == classId && s.status == StudentStatus.active)
      .toList();
  return {
    for (final (i, s) in roll.indexed)
      s.id: i == 0 ? AttendanceStatus.absent : AttendanceStatus.present,
  };
}

(int, int) _counts(AdminAgenda agenda) {
  int count(AgendaItemKind kind) =>
      agenda.items.firstWhere((item) => item.kind == kind).count;
  return (
    count(AgendaItemKind.awaitingProcessing),
    count(AgendaItemKind.notSubmitted),
  );
}

/// The in-app sample: the admin's services and the sample teacher's, over
/// one shared store, as MyApp wires them.
class _Sample {
  final attendance = MockAttendanceService(now: () => _now);
  final classes = MockClassService();
  late final myClasses = MockMyClassesService(classes: classes);
  late final registers = MockRegisterService(
    attendance: attendance,
    classes: classes,
    now: () => _now,
  );
  late final students = MockStudentService(classes: classes, now: () => _now);
  late final agenda = LiveAdminAgendaService(
    attendance: attendance,
    classes: classes,
    now: () => _now,
  );
}

void main() {
  late _Sample sample;
  setUp(() => sample = _Sample());

  test('Mr. Ali teaches 5 Bijak, 4 Cerdik and 5 Cerdik', () async {
    final classes = await sample.myClasses.watchMyClasses().first;
    expect(classes.map((c) => c.name), ['4 Cerdik', '5 Bijak', '5 Cerdik']);
    expect(
      MockAttendance.teachers
          .firstWhere((t) => t.id == MockAttendance.sampleTeacherId)
          .displayName,
      'Mr. Ali',
    );
  });

  test('today: two of his registers wait for the office, one is not '
      'submitted', () async {
    Future<AttendanceRegister?> today(String classId) =>
        sample.registers.watchRegister(classId, _today).first;
    expect((await today('5-bijak'))!.isProcessed, isFalse);
    expect((await today('4-cerdik'))!.isProcessed, isFalse);
    expect(await today('5-cerdik'), isNull);
  });

  test('a first submission appears on the admin\'s dashboard', () async {
    final before = await sample.agenda.watchToday().first;
    expect(_counts(before), (3, 2));

    await sample.registers.submitRegister(
      '5-cerdik',
      _today,
      _marks('5-cerdik'),
    );

    final after = await sample.agenda.watchToday().first;
    expect(_counts(after), (4, 1));
    expect(after.progress?.text, '7 of 8 classes submitted today');
    final onAdminList = await sample.attendance.watchRegistersOn(_today).first;
    final register = onAdminList.firstWhere((r) => r.classId == '5-cerdik');
    expect(register.teacherId, 'sample-ali');
    expect(register.className, '5 Cerdik');
  });

  test('the admin\'s Done locks a register and Undo unlocks it', () async {
    final id = AttendanceRegister.idFor('5-bijak', _today);
    await sample.attendance.markProcessed(id, adminUid: 'sample-admin');
    await expectLater(
      sample.registers.submitRegister('5-bijak', _today, _marks('5-bijak')),
      throwsA(isA<RegisterLockedException>()),
    );

    await sample.attendance.markUnprocessed(id);
    await sample.registers.submitRegister('5-bijak', _today, _marks('5-bijak'));
    // The admin sees that the teacher changed it.
    final seen = (await sample.attendance.watchRegister(id).first)!;
    expect(seen.editedAt, _now);
    expect(seen.entries, _marks('5-bijak'));
  });

  test('another teacher\'s sample class is refused', () async {
    await expectLater(
      sample.registers.submitRegister('5-mesra', _today, _marks('5-mesra')),
      throwsA(isA<NotYourClassException>()),
    );
  });

  test('student changes show on the admin\'s student list', () async {
    final (:id, result: _) = await sample.students.addStudent(
      '5-cerdik',
      name: 'Nadia binti Hafiz',
      guardianName: 'Hafiz bin Sulong',
      guardianPhone: '012-000 9001',
    );
    List<Student> adminList() =>
        sample.classes.students.where((s) => s.classId == '5-cerdik').toList();
    final added = adminList().firstWhere((s) => s.id == id);
    expect(added.guardianPhone, '+60120009001');
    expect(added.updatedBy, 'sample-ali');

    await sample.students.archiveStudent(id);
    final adminView = await sample.classes.watchStudents('5-cerdik').first;
    expect(
      adminView.firstWhere((s) => s.id == id).status,
      StudentStatus.archived,
    );
  });

  testWidgets('MyApp shares one sample store between admin and teacher', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(FakeAuthService()));
    final context = tester.element(find.byType(MaterialApp));
    final registers = context.read<RegisterService>() as MockRegisterService;
    expect(registers.attendance, same(context.read<AttendanceService>()));
    expect(registers.classes, same(context.read<ClassService>()));
    final students = context.read<StudentService>() as MockStudentService;
    expect(students.classes, same(context.read<ClassService>()));
    final myClasses = context.read<MyClassesService>() as MockMyClassesService;
    expect(myClasses.classes, same(context.read<ClassService>()));
  });
}
