import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/services/attendance_service.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/record_write_service.dart';

// RecordWriteService.transferStudent (FR-09) over the in-memory services.
// The Firestore writes it makes are checked against firestore.rules in
// tools/rules-test.
void main() {
  final day = DateTime(2026, 10, 20);
  const bijak = SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 'ali');
  const mesra = SchoolClass(id: '5-mesra', name: '5 Mesra', teacherId: 'tan');
  const aisyah = Student(id: 'b1', name: 'Aisyah', classId: '5-bijak');

  late InMemoryClassService classes;
  late InMemoryAttendanceService attendance;

  setUp(() {
    classes = InMemoryClassService(
      classes: const [bijak, mesra],
      students: const [aisyah],
    );
    attendance = InMemoryAttendanceService();
  });

  AttendanceRegister register(
    String classId,
    Map<String, AttendanceStatus> entries, {
    RegisterStatus status = RegisterStatus.submitted,
  }) => AttendanceRegister(
    classId: classId,
    className: classId,
    date: day,
    entries: entries,
    status: status,
    editedAt: DateTime(2026, 10, 20, 8),
  );

  AttendanceRegister? today(String classId) =>
      attendance[AttendanceRegister.idFor(classId, day)];

  Future<bool> transfer({bool moveToday = true}) =>
      RecordWriteService.transferStudent(
        classService: classes,
        attendanceService: attendance,
        student: aisyah,
        toClass: mesra,
        moveTodayAttendance: moveToday,
        date: day,
        currentUid: () => 'admin',
      );

  test('moves the student, recording who and when', () async {
    await transfer();
    final moved = classes.student('b1')!;
    expect(moved.classId, '5-mesra');
    expect(moved.updatedBy, 'admin');
    expect(moved.updatedAt, isNotNull);
    expect(moved.name, 'Aisyah');
  });

  test('a student cannot be moved to the class they are in', () {
    expect(
      RecordWriteService.transferStudent(
        classService: classes,
        attendanceService: attendance,
        student: aisyah,
        toClass: bijak,
        moveTodayAttendance: true,
        date: day,
      ),
      throwsStateError,
    );
  });

  test("today's mark moves when both registers are unprocessed", () async {
    attendance
      ..put(register('5-bijak', {'b1': AttendanceStatus.late}))
      ..put(register('5-mesra', {'m1': AttendanceStatus.present}));

    expect(await transfer(), isTrue);
    expect(today('5-bijak')!.entries, isEmpty);
    expect(today('5-mesra')!.entries, {
      'm1': AttendanceStatus.present,
      'b1': AttendanceStatus.late,
    });
    // Nothing else in the registers changes.
    expect(today('5-mesra')!.editedAt, DateTime(2026, 10, 20, 8));
  });

  test('the mark is kept when the new class has not submitted', () async {
    attendance.put(register('5-bijak', {'b1': AttendanceStatus.absent}));

    expect(await transfer(), isFalse);
    expect(today('5-bijak')!.entries, {'b1': AttendanceStatus.absent});
    expect(today('5-mesra'), isNull);
    expect(classes.student('b1')!.classId, '5-mesra');
  });

  test('the mark is kept when either register is processed', () async {
    attendance
      ..put(register('5-bijak', {'b1': AttendanceStatus.absent}))
      ..put(register('5-mesra', {}, status: RegisterStatus.processed));
    expect(await transfer(), isFalse);
    expect(today('5-bijak')!.entries, {'b1': AttendanceStatus.absent});
    expect(today('5-mesra')!.entries, isEmpty);
  });

  test('a mark the new class already has is not overwritten', () async {
    attendance
      ..put(register('5-bijak', {'b1': AttendanceStatus.absent}))
      ..put(register('5-mesra', {'b1': AttendanceStatus.present}));

    expect(await transfer(), isFalse);
    expect(today('5-bijak')!.entries, {'b1': AttendanceStatus.absent});
    expect(today('5-mesra')!.entries, {'b1': AttendanceStatus.present});
  });

  test('with the switch off, no mark moves', () async {
    attendance
      ..put(register('5-bijak', {'b1': AttendanceStatus.late}))
      ..put(register('5-mesra', {}));

    expect(await transfer(moveToday: false), isFalse);
    expect(today('5-bijak')!.entries, {'b1': AttendanceStatus.late});
    expect(today('5-mesra')!.entries, isEmpty);
  });
}
