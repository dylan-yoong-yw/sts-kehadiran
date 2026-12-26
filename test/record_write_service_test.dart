import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/transfer_hours.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/services/attendance_service.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/record_write_service.dart';

const _classes = [
  SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 'ali'),
  SchoolClass(id: '5-mesra', name: '5 Mesra', teacherId: 'tan'),
];
const _bijak = '5-bijak';
const _mesra = '5-mesra';
const _aisyah = Student(id: 'b1', name: 'Aisyah', classId: _bijak);

/// The instant it is this time in Malaysia (UTC+8) in October 2026,
/// whatever the time zone of the computer running the test.
DateTime _malaysia(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 10, day, hour - 8, minute);

final _afterSchool = _malaysia(20, 15);

/// The register of [classId] for Tuesday 20 October 2026.
AttendanceRegister _register(
  String classId, {
  Map<String, AttendanceStatus> entries = const {},
}) => AttendanceRegister(
  classId: classId,
  className: classId,
  date: DateTime(2026, 10, 20),
  entries: entries,
  submittedAt: DateTime(2026, 10, 20, 7, 30),
);

/// The same scenarios run against each implementation.
abstract class _World {
  ClassService get classService;
  FirebaseFirestore? get firestore => null;

  Future<Student> aisyah();
  Future<void> putRegister(AttendanceRegister register);
  Future<AttendanceRegister?> register(String classId);

  Future<void> transfer({String to = _mesra, DateTime? now}) =>
      RecordWriteService.transferStudent(
        classService: classService,
        student: _aisyah,
        toClass: _classes.firstWhere((c) => c.id == to),
        now: now ?? _afterSchool,
        firestore: firestore,
        currentUid: () => 'admin',
      );
}

class _InMemoryWorld extends _World {
  @override
  final InMemoryClassService classService = InMemoryClassService(
    classes: _classes,
    students: const [_aisyah],
  );
  final attendance = InMemoryAttendanceService();

  @override
  Future<Student> aisyah() async => classService.student('b1')!;

  @override
  Future<void> putRegister(AttendanceRegister register) async =>
      attendance.put(register);

  @override
  Future<AttendanceRegister?> register(String classId) async =>
      attendance[AttendanceRegister.idFor(classId, DateTime(2026, 10, 20))];
}

class _FirestoreWorld extends _World {
  @override
  final FirebaseFirestore firestore = FakeFirebaseFirestore();

  @override
  late final classService = FirestoreClassService(firestore: firestore);

  Future<void> seed() async {
    for (final c in _classes) {
      await firestore.collection('classes').doc(c.id).set(c.toMap());
    }
    await firestore.collection('students').doc('b1').set(_aisyah.toMap());
  }

  @override
  Future<Student> aisyah() async {
    final doc = await firestore.collection('students').doc('b1').get();
    return Student.fromMap('b1', doc.data()!);
  }

  @override
  Future<void> putRegister(AttendanceRegister register) =>
      firestore.collection('attendance').doc(register.id).set(register.toMap());

  @override
  Future<AttendanceRegister?> register(String classId) async {
    final id = AttendanceRegister.idFor(classId, DateTime(2026, 10, 20));
    final data = (await firestore.collection('attendance').doc(id).get())
        .data();
    return data == null ? null : AttendanceRegister.fromMap(id, data);
  }
}

// RecordWriteService.transferStudent (FR-09). The Firestore writes it makes
// are checked against firestore.rules in tools/rules-test.
// 19 October 2026 is a Monday.
void main() {
  for (final (name, create) in <(String, Future<_World> Function())>[
    ('in memory', () async => _InMemoryWorld()),
    (
      'Firestore',
      () async {
        final world = _FirestoreWorld();
        await world.seed();
        return world;
      },
    ),
  ]) {
    group(name, () {
      late _World world;
      setUp(() async => world = await create());

      for (final (label, now) in [
        ('at 2:30 PM on a weekday', _malaysia(20, 14, 30)),
        ('on Saturday morning', _malaysia(24, 9)),
        ('on Sunday morning', _malaysia(25, 9)),
      ]) {
        test('$label, moves the student, recording who and when', () async {
          await world.transfer(now: now);
          final moved = await world.aisyah();
          expect(moved.classId, _mesra);
          expect(moved.updatedBy, 'admin');
          expect(moved.updatedAt, isNotNull);
          expect(moved.name, 'Aisyah');
        });
      }

      test('refused on a weekday before 2:30 PM', () async {
        for (final now in [_malaysia(19, 0), _malaysia(20, 14, 29)]) {
          await expectLater(
            world.transfer(now: now),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                transferHoursMessage,
              ),
            ),
          );
        }
        expect(await world.aisyah(), _aisyah);
      });

      test('a student cannot be moved to the class they are in', () async {
        await expectLater(world.transfer(to: _bijak), throwsStateError);
        expect(await world.aisyah(), _aisyah);
      });

      test(
        "no mark moves: today's stays in the old class's register",
        () async {
          final from = _register(
            _bijak,
            entries: const {'b1': AttendanceStatus.late},
          );
          final to = _register(
            _mesra,
            entries: const {'m1': AttendanceStatus.present},
          );
          await world.putRegister(from);
          await world.putRegister(to);

          await world.transfer();

          expect((await world.aisyah()).classId, _mesra);
          expect(await world.register(_bijak), from);
          expect(await world.register(_mesra), to);
        },
      );
    });
  }
}
