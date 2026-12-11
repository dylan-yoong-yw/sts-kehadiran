import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/services/ai_client.dart';
import 'package:sts_kehadiran/services/my_classes_service.dart';
import 'package:sts_kehadiran/services/register_service.dart';
import 'package:sts_kehadiran/services/student_service.dart';

/// Shared data and stand-ins for the AI summary tests (FR-AI-01 to 03).

const bijak = SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 't1');

const students = [
  Student(
    id: 's1',
    name: 'Alice Tan',
    classId: '5-bijak',
    guardianName: 'Tan Ah Kow',
    guardianPhone: '0123456781',
  ),
  Student(
    id: 's2',
    name: 'Bob Lee',
    classId: '5-bijak',
    guardianName: 'Lee Mei Ling',
    guardianPhone: '0123456782',
  ),
  Student(
    id: 's3',
    name: 'Chong Wei',
    classId: '5-bijak',
    guardianName: 'Chong Kah Hin',
    guardianPhone: '0123456783',
  ),
];

/// A register of 5 Bijak on [day] with marks for s1, s2 and s3, each "P",
/// "A" or "L".
AttendanceRegister register(DateTime day, String s1, String s2, String s3) {
  AttendanceStatus mark(String letter) => switch (letter) {
    'P' => AttendanceStatus.present,
    'A' => AttendanceStatus.absent,
    _ => AttendanceStatus.late,
  };
  return AttendanceRegister(
    classId: bijak.id,
    className: bijak.name,
    date: day,
    entries: {'s1': mark(s1), 's2': mark(s2), 's3': mark(s3)},
  );
}

/// October 2026, counted by hand: s1 4/4 = 100%, s2 1/4 = 25%,
/// s3 2/4 = 50%; class 7/12 = 58.3%; most absences on 6 October.
List<AttendanceRegister> octoberRegisters() => [
  register(DateTime(2026, 10, 1), 'P', 'A', 'L'),
  register(DateTime(2026, 10, 2), 'P', 'A', 'P'),
  register(DateTime(2026, 10, 5), 'P', 'P', 'A'),
  register(DateTime(2026, 10, 6), 'P', 'A', 'A'),
];

/// [RegisterService] that serves the registers [all] returns, by month.
class StubRegisterService implements RegisterService {
  StubRegisterService(this.all);

  final List<AttendanceRegister> Function() all;

  @override
  Stream<List<AttendanceRegister>> watchRegisters(
    String classId,
    DateTime month,
  ) => Stream.value([
    for (final r in all())
      if (r.classId == classId &&
          r.date.year == month.year &&
          r.date.month == month.month)
        r,
  ]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// [StudentService] that serves [students] for every class.
class StubStudentService implements StudentService {
  const StubStudentService(this.students);

  final List<Student> students;

  @override
  Stream<List<Student>> watchStudents(
    String classId, {
    bool includeArchived = false,
  }) => Stream.value(students);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// [MyClassesService] with fixed [classes].
class StubMyClassesService implements MyClassesService {
  const StubMyClassesService(this.classes);

  final List<SchoolClass> classes;

  @override
  Stream<List<SchoolClass>> watchMyClasses() => Stream.value(classes);
}

/// [AiClient] that records each prompt and answers with [reply].
class RecordingAiClient implements AiClient {
  RecordingAiClient(this.reply);

  final Future<String> Function(String prompt) reply;
  final prompts = <String>[];

  @override
  Future<String> generate({
    required String systemInstruction,
    required String prompt,
  }) {
    prompts.add(prompt);
    return reply(prompt);
  }
}
