import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/services/attendance_service.dart';
import 'package:sts_kehadiran/services/register_service.dart';
import 'package:sts_kehadiran/services/save_result.dart';
import 'package:sts_kehadiran/services/teacher_exceptions.dart';

import 'fakes/fake_attendance_service.dart';
import 'fakes/fake_class_service.dart';
import 'fakes/fake_register_service.dart';

const _p = AttendanceStatus.present;
const _a = AttendanceStatus.absent;
const _l = AttendanceStatus.late;

const _classes = [
  SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 'ali'),
  SchoolClass(id: '5-mesra', name: '5 Mesra', teacherId: 'tan'),
  SchoolClass(id: '1-amanah', name: '1 Amanah'),
];

const _students = [
  Student(id: 'b1', name: 'Aisyah', classId: '5-bijak'),
  Student(id: 'b2', name: 'Bella', classId: '5-bijak'),
  Student(id: 'b3', name: 'Chong', classId: '5-bijak'),
  Student(
    id: 'b4',
    name: 'Daniel',
    classId: '5-bijak',
    status: StudentStatus.archived,
  ),
  Student(
    id: 'b5',
    name: 'Farah',
    classId: '5-bijak',
    status: StudentStatus.pastStudent,
  ),
  Student(id: 'm1', name: 'Emily', classId: '5-mesra'),
];

final _day = DateTime(2026, 10, 21);

/// The time on the phone: 7:30 in the morning of [_day].
final _now = DateTime(2026, 10, 21, 7, 30);

const _marks = {'b1': _p, 'b2': _a, 'b3': _l};

/// The same scenarios run against each implementation, through these
/// accessors, so the in-app sample behaves like Firestore.
abstract class _World {
  RegisterService serviceFor(String uid, {DateTime? now});

  /// The stored register, read the way the admin's screens read it.
  Future<AttendanceRegister?> stored(String classId, DateTime date);

  /// How many registers are stored for [classId].
  Future<int> countFor(String classId);

  /// An admin pressing "Done" or "Undo".
  Future<void> markProcessed(String id);
  Future<void> markUnprocessed(String id);

  /// An admin's transfer of a student to [classId] (FR-09).
  Future<void> transfer(String studentId, String classId);

  /// A register stored directly, as if submitted earlier.
  Future<void> seedRegister(AttendanceRegister register);
}

class _InMemoryWorld implements _World {
  final attendance = FakeAttendanceService(now: () => _now);
  final classes = FakeClassService(classes: _classes, students: _students);

  @override
  RegisterService serviceFor(String uid, {DateTime? now}) =>
      InMemoryRegisterService(
        attendance: attendance,
        classes: classes,
        currentUid: () => uid,
        now: () => now ?? _now,
      );

  @override
  Future<AttendanceRegister?> stored(String classId, DateTime date) async =>
      attendance[AttendanceRegister.idFor(classId, date)];

  @override
  Future<int> countFor(String classId) async =>
      attendance.registers.where((r) => r.classId == classId).length;

  @override
  Future<void> markProcessed(String id) =>
      attendance.markProcessed(id, adminUid: 'admin');

  @override
  Future<void> markUnprocessed(String id) => attendance.markUnprocessed(id);

  @override
  Future<void> transfer(String studentId, String classId) async {
    final student = classes.student(studentId)!;
    classes.putStudent(
      Student(id: student.id, name: student.name, classId: classId),
    );
  }

  @override
  Future<void> seedRegister(AttendanceRegister register) async =>
      attendance.put(register);
}

class _FirestoreWorld implements _World {
  final db = FakeFirebaseFirestore();

  Future<void> seed() async {
    for (final c in _classes) {
      await db.collection('classes').doc(c.id).set(c.toMap());
    }
    for (final s in _students) {
      await db.collection('students').doc(s.id).set(s.toMap());
    }
  }

  @override
  RegisterService serviceFor(String uid, {DateTime? now}) =>
      FirestoreRegisterService(
        firestore: db,
        currentUid: () => uid,
        now: () => now ?? _now,
      );

  @override
  Future<AttendanceRegister?> stored(String classId, DateTime date) async {
    final id = AttendanceRegister.idFor(classId, date);
    final data = (await db.collection('attendance').doc(id).get()).data();
    return data == null ? null : AttendanceRegister.fromMap(id, data);
  }

  @override
  Future<int> countFor(String classId) async =>
      (await db
              .collection('attendance')
              .where('classId', isEqualTo: classId)
              .get())
          .size;

  @override
  Future<void> markProcessed(String id) =>
      FirestoreAttendanceService(firestore: db)
          .markProcessed(id, adminUid: 'admin');

  @override
  Future<void> markUnprocessed(String id) =>
      FirestoreAttendanceService(firestore: db).markUnprocessed(id);

  @override
  Future<void> transfer(String studentId, String classId) =>
      db.collection('students').doc(studentId).update({'classId': classId});

  @override
  Future<void> seedRegister(AttendanceRegister register) =>
      db.collection('attendance').doc(register.id).set(register.toMap());
}

AttendanceRegister _seeded(String classId, DateTime date) => AttendanceRegister(
  classId: classId,
  className: classId,
  date: date,
  teacherId: 'ali',
  entries: const {'b1': _p},
  submittedAt: date.add(const Duration(hours: 7)),
);

void main() {
  group('Firestore fields', () {
    test('a new register has exactly the fields the rules require', () {
      expect(
        newRegisterFields(
          classId: '5-bijak',
          className: '5 Bijak',
          date: DateTime(2026, 10, 21, 15),
          teacherId: 'ali',
          entries: _marks,
          at: 'SERVER_TIME',
        ),
        {
          'classId': '5-bijak',
          'className': '5 Bijak',
          'date': '2026-10-21',
          'teacherId': 'ali',
          'entries': {'b1': 'present', 'b2': 'absent', 'b3': 'late'},
          'status': 'submitted',
          'submittedAt': 'SERVER_TIME',
          'processedAt': null,
          'processedBy': null,
          'editedAt': null,
        },
      );
    });

    test('a resubmission changes only entries, submittedAt and editedAt', () {
      expect(
        resubmitFields(
          existing: _seeded('5-bijak', _day),
          entries: const {'b1': _a},
          at: 'SERVER_TIME',
        ),
        {
          'entries': {'b1': 'absent'},
          'submittedAt': 'SERVER_TIME',
          'editedAt': 'SERVER_TIME',
        },
      );
    });

    // Checked on the fields themselves: Firestore replaces the whole entries
    // map, but fake_cloud_firestore merges it, which would hide a lost mark.
    test("a resubmission writes a transferred student's mark again", () {
      final fields = resubmitFields(
        // b1 is marked present, then transferred.
        existing: _seeded('5-bijak', _day),
        entries: const {'b2': _a, 'b3': _l},
        at: 'SERVER_TIME',
      );
      expect(fields['entries'], {
        'b1': 'present',
        'b2': 'absent',
        'b3': 'late',
      });
    });
  });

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
      late RegisterService ali;
      setUp(() async {
        world = await create();
        ali = world.serviceFor('ali');
      });

      test('submits a new register with every field', () async {
        expect(
          await ali.submitRegister('5-bijak', _day, _marks),
          SaveResult.sent,
        );
        final register = (await world.stored('5-bijak', _day))!;
        expect(register.id, '5-bijak_2026-10-21');
        expect(register.className, '5 Bijak');
        expect(register.teacherId, 'ali');
        expect(register.entries, _marks);
        expect(register.status, RegisterStatus.submitted);
        expect(register.submittedAt, isNotNull);
        expect(register.processedAt, isNull);
        expect(register.processedBy, isNull);
        expect(register.editedAt, isNull);
      });

      test('submitting twice keeps one register and marks it edited', () async {
        await ali.submitRegister('5-bijak', _day, _marks);
        await ali.submitRegister('5-bijak', _day, const {
          'b1': _a,
          'b2': _p,
          'b3': _p,
        });
        expect(await world.countFor('5-bijak'), 1);
        final register = (await world.stored('5-bijak', _day))!;
        expect(register.entries, {'b1': _a, 'b2': _p, 'b3': _p});
        expect(register.editedAt, isNotNull);
        expect(register.status, RegisterStatus.submitted);
        expect(register.teacherId, 'ali');
      });

      test('a retry of the same submission creates no duplicate', () async {
        for (var i = 0; i < 3; i++) {
          await ali.submitRegister('5-bijak', _day, _marks);
        }
        expect(await world.countFor('5-bijak'), 1);
      });

      test('a processed register is locked until the admin undoes', () async {
        await ali.submitRegister('5-bijak', _day, _marks);
        final id = AttendanceRegister.idFor('5-bijak', _day);
        await world.markProcessed(id);

        await expectLater(
          ali.submitRegister('5-bijak', _day, const {
            'b1': _a,
            'b2': _a,
            'b3': _a,
          }),
          throwsA(
            isA<RegisterLockedException>()
                .having((e) => e.registerId, 'registerId', id)
                .having(
                  (e) => e.message,
                  'message',
                  'Already processed by the office; ask the admin to undo.',
                ),
          ),
        );
        final locked = (await world.stored('5-bijak', _day))!;
        expect(locked.entries, _marks);
        expect(locked.isProcessed, isTrue);
        expect(locked.editedAt, isNull);

        await world.markUnprocessed(id);
        await ali.submitRegister('5-bijak', _day, const {
          'b1': _a,
          'b2': _a,
          'b3': _a,
        });
        expect((await world.stored('5-bijak', _day))!.count(_a), 3);
      });

      test('every active student must be marked', () async {
        await expectLater(
          ali.submitRegister('5-bijak', _day, const {'b1': _p}),
          throwsA(
            isA<RegisterValidationException>()
                .having((e) => e.missingStudentIds, 'missing', {'b2', 'b3'})
                .having(
                  (e) => e.message,
                  'message',
                  '2 students have not been marked yet.',
                ),
          ),
        );
        expect(await world.stored('5-bijak', _day), isNull);
      });

      test('archived students need no mark but may have one', () async {
        // b4 is archived: not required ...
        await ali.submitRegister('5-bijak', _day, _marks);
        // ... and allowed, e.g. in a register from before they left.
        await ali.submitRegister('5-bijak', _day, {..._marks, 'b4': _a});
        expect((await world.stored('5-bijak', _day))!.entries['b4'], _a);
      });

      test(
        'past students need no mark, and keep the marks they have',
        () async {
          await ali.submitRegister('5-bijak', _day, {..._marks, 'b5': _a});
          await ali.submitRegister('5-bijak', _day, _marks);
          expect((await world.stored('5-bijak', _day))!.entries['b5'], _a);
        },
      );

      test("resubmitting keeps a transferred student's mark", () async {
        await ali.submitRegister('5-bijak', _day, _marks);
        await world.transfer('b2', '5-mesra');
        // Bella is no longer on the teacher's list, so has no mark here.
        await ali.submitRegister('5-bijak', _day, const {'b1': _l, 'b3': _p});

        final register = (await world.stored('5-bijak', _day))!;
        expect(register.entries, {'b1': _l, 'b2': _a, 'b3': _p});
        expect(register.editedAt, isNotNull);
      });

      test("resubmitting keeps an archived student's mark", () async {
        await ali.submitRegister('5-bijak', _day, {..._marks, 'b4': _a});
        await ali.submitRegister('5-bijak', _day, _marks);
        expect((await world.stored('5-bijak', _day))!.entries['b4'], _a);
      });

      test('resubmitting still refuses students never in the class', () async {
        await ali.submitRegister('5-bijak', _day, _marks);
        await expectLater(
          ali.submitRegister('5-bijak', _day, {..._marks, 'm1': _p}),
          throwsA(
            isA<RegisterValidationException>().having(
              (e) => e.unknownStudentIds,
              'unknown',
              {'m1'},
            ),
          ),
        );
        expect((await world.stored('5-bijak', _day))!.entries, _marks);
      });

      test('students of another class cannot be marked', () async {
        await expectLater(
          ali.submitRegister('5-bijak', _day, {..._marks, 'm1': _p}),
          throwsA(
            isA<RegisterValidationException>().having(
              (e) => e.unknownStudentIds,
              'unknown',
              {'m1'},
            ),
          ),
        );
        expect(await world.stored('5-bijak', _day), isNull);
      });

      test('a future date is refused, by the phone\'s local date', () async {
        final tomorrow = DateTime(2026, 10, 22);
        await expectLater(
          ali.submitRegister('5-bijak', tomorrow, _marks),
          throwsA(same(RegisterValidationException.futureDate)),
        );
        // Just after local midnight the new day is today, whatever the
        // UTC date.
        final justAfterMidnight = world.serviceFor(
          'ali',
          now: DateTime(2026, 10, 22, 0, 5),
        );
        await justAfterMidnight.submitRegister('5-bijak', tomorrow, _marks);
        expect(await world.stored('5-bijak', tomorrow), isNotNull);
      });

      test('a past day can still be submitted', () async {
        final monday = DateTime(2026, 10, 19);
        await ali.submitRegister('5-bijak', monday, _marks);
        expect((await world.stored('5-bijak', monday))!.entries, _marks);
      });

      test('another teacher\'s class is refused', () async {
        await expectLater(
          world.serviceFor('tan').submitRegister('5-bijak', _day, _marks),
          throwsA(
            isA<NotYourClassException>().having(
              (e) => e.classId,
              'classId',
              '5-bijak',
            ),
          ),
        );
        expect(await world.stored('5-bijak', _day), isNull);
      });

      test(
        'a teacher with no class, or a class with none, is refused',
        () async {
          await expectLater(
            world.serviceFor('lee').submitRegister('5-bijak', _day, _marks),
            throwsA(isA<NotYourClassException>()),
          );
          await expectLater(
            ali.submitRegister('1-amanah', _day, const {}),
            throwsA(isA<NotYourClassException>()),
          );
          await expectLater(
            ali.submitRegister('no-such-class', _day, const {}),
            throwsA(isA<NotYourClassException>()),
          );
        },
      );

      test('watchRegister emits null, then the submitted register', () async {
        final updates = ali.watchRegister('5-bijak', _day).take(2).toList();
        await Future<void>.delayed(Duration.zero);
        await ali.submitRegister('5-bijak', _day, _marks);
        final [before, after] = await updates;
        expect(before, isNull);
        expect(after!.entries, _marks);
      });

      test('watchRegisters lists one class\'s month, oldest first', () async {
        for (final date in [
          DateTime(2026, 10, 20),
          DateTime(2026, 9, 30),
          DateTime(2026, 10, 1),
          DateTime(2026, 11, 1),
          DateTime(2026, 10, 31),
        ]) {
          await world.seedRegister(_seeded('5-bijak', date));
        }
        await world.seedRegister(_seeded('5-mesra', DateTime(2026, 10, 2)));

        final october = await ali
            .watchRegisters('5-bijak', DateTime(2026, 10, 15))
            .first;
        expect(october.map((r) => AttendanceRegister.dateKey(r.date)), [
          '2026-10-01',
          '2026-10-20',
          '2026-10-31',
        ]);
      });

      test('watchRegisters handles December and February', () async {
        await world.seedRegister(_seeded('5-bijak', DateTime(2026, 12, 31)));
        await world.seedRegister(_seeded('5-bijak', DateTime(2027, 1, 1)));
        await world.seedRegister(_seeded('5-bijak', DateTime(2027, 2, 28)));
        await world.seedRegister(_seeded('5-bijak', DateTime(2027, 3, 1)));
        final december = await ali
            .watchRegisters('5-bijak', DateTime(2026, 12))
            .first;
        expect(december.single.date, DateTime(2026, 12, 31));
        final february = await ali
            .watchRegisters('5-bijak', DateTime(2027, 2, 10))
            .first;
        expect(february.single.date, DateTime(2027, 2, 28));
      });
    });
  }

  group('in-memory store shared with the admin', () {
    test('a submission shows in the admin\'s list for the day', () async {
      final world = _InMemoryWorld();
      final adminDay = world.attendance.watchRegistersOn(_day);
      final lists = adminDay.map((l) => l.length).take(2).toList();
      await Future<void>.delayed(Duration.zero);
      await world.serviceFor('ali').submitRegister('5-bijak', _day, _marks);
      expect(await lists, [0, 1]);
    });
  });

  group('fake', () {
    late FakeRegisterService service;
    setUp(() {
      service = FakeRegisterService(
        attendance: FakeAttendanceService(),
        classes: FakeClassService(classes: _classes, students: _students),
        currentUid: () => 'ali',
        now: () => _now,
      );
    });

    test('offline: saved, but reported as queued', () async {
      service.offline = true;
      expect(
        await service.submitRegister('5-bijak', _day, _marks),
        SaveResult.queued,
      );
      expect(await service.watchRegister('5-bijak', _day).first, isNotNull);
      expect(service.submissions.single.$2, '2026-10-21');
    });

    test('write errors and gates', () async {
      service.writeGate = Completer<void>();
      var done = false;
      final pending = service
          .submitRegister('5-bijak', _day, _marks)
          .then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      service.writeGate!.complete();
      await pending;
      expect(done, isTrue);

      service.writeError = StateError('boom');
      expect(service.submitRegister('5-bijak', _day, _marks), throwsStateError);
    });

    test('streams can be held loading or fail', () async {
      service.watchError = StateError('offline');
      expect(service.watchRegister('5-bijak', _day).first, throwsStateError);
      expect(service.watchRegisters('5-bijak', _day).first, throwsStateError);
      service
        ..watchError = null
        ..loading = true;
      var emitted = false;
      final sub = service
          .watchRegister('5-bijak', _day)
          .listen((_) => emitted = true);
      await Future<void>.delayed(Duration.zero);
      expect(emitted, isFalse);
      await sub.cancel();
    });
  });

  group('sendOrQueue', () {
    const wait = Duration(milliseconds: 20);

    test('sent when the server confirms in time', () async {
      expect(await sendOrQueue(Future.value(), wait: wait), SaveResult.sent);
    });

    test('queued when the server does not answer in time', () async {
      final never = Completer<void>();
      expect(await sendOrQueue(never.future, wait: wait), SaveResult.queued);
    });

    test('an error within the wait is thrown', () {
      expect(
        sendOrQueue(Future.error(FirebaseException(plugin: 'x')), wait: wait),
        throwsA(isA<FirebaseException>()),
      );
    });

    test('an error after the wait is only logged', () async {
      final late = Completer<void>();
      expect(await sendOrQueue(late.future, wait: wait), SaveResult.queued);
      late.completeError(StateError('refused later'));
      // Would fail the test as an unhandled error if not caught.
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
  });
}
