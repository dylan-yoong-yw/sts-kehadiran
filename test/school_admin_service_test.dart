import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/validators.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/models/teacher.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/save_result.dart';
import 'package:sts_kehadiran/services/school_admin_service.dart';
import 'package:sts_kehadiran/services/teacher_exceptions.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';

import 'fakes/fake_attendance_service.dart';
import 'fakes/fake_class_service.dart';
import 'fakes/fake_school_admin_service.dart';
import 'fakes/fake_teacher_service.dart';

const _admin = 'admin-1';

const _classes = [
  SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 'ali'),
  SchoolClass(id: '1-amanah', name: '1 Amanah'),
];

const _students = [
  Student(
    id: 'b1',
    name: 'Aisyah binti Kamal',
    classId: '5-bijak',
    guardianName: 'Kamal bin Yusof',
    guardianPhone: '+60120000001',
  ),
  Student(
    id: 'b2',
    name: 'Bella Tiong',
    classId: '5-bijak',
    guardianName: 'Tiong Hui Ling',
    guardianPhone: '+60120000002',
    status: StudentStatus.archived,
  ),
];

/// Graduated from 5 Bijak in a year-end promotion.
const _past = Student(
  id: 'b9',
  name: 'Gopal Raj',
  classId: '5-bijak',
  guardianName: 'Raj Kumar',
  guardianPhone: '+60120000009',
  status: StudentStatus.pastStudent,
);

final _now = DateTime(2026, 10, 21, 7, 30);

const _ali = Teacher(
  id: 'ali',
  title: 'Mr.',
  name: 'Ali',
  classIds: ['5-bijak'],
);

/// A register of [classId] marking [studentIds].
AttendanceRegister _register(String classId, List<String> studentIds) =>
    AttendanceRegister(
      classId: classId,
      className: classId,
      date: DateTime(2026, 10, 20),
      teacherId: 'ali',
      entries: {for (final id in studentIds) id: AttendanceStatus.absent},
      submittedAt: DateTime(2026, 10, 20, 7, 30),
    );

/// The same scenarios run against each implementation, so the in-app
/// sample behaves like Firestore.
abstract class _World {
  SchoolAdminService get service;

  /// Classes and students, read the way the admin's screens read them.
  ClassService get reader;

  /// Assigns class teachers, as the admin's screens do.
  TeacherService get teachers;

  Future<SchoolClass?> storedClass(String id);
  Future<Student?> storedStudent(String id);
  Future<void> putRegister(AttendanceRegister register);

  /// Stores [student] directly.
  Future<void> putStudent(Student student);

  /// Moves a student to another class, as the transfer does (FR-09).
  Future<void> transfer(String studentId, String classId);
}

/// The classes in the profile of teacher `ali`.
Future<List<String>> _aliClassIds(_World world) async =>
    (await world.teachers.watchTeachers().first).single.classIds;

class _InMemoryWorld implements _World {
  final classes = FakeClassService(classes: _classes, students: _students);
  final attendance = FakeAttendanceService();

  @override
  late final FakeTeacherService teachers = FakeTeacherService(
    classes: classes,
    teachers: [_ali],
  );

  @override
  late final SchoolAdminService service = InMemorySchoolAdminService(
    classes: classes,
    attendance: attendance,
    teachers: teachers,
    currentUid: () => _admin,
    now: () => _now,
  );

  @override
  ClassService get reader => classes;

  @override
  Future<SchoolClass?> storedClass(String id) async => classes[id];

  @override
  Future<Student?> storedStudent(String id) async => classes.student(id);

  @override
  Future<void> putRegister(AttendanceRegister register) async =>
      attendance.put(register);

  @override
  Future<void> putStudent(Student student) async => classes.putStudent(student);

  @override
  Future<void> transfer(String studentId, String classId) async {
    final student = classes.student(studentId)!;
    classes.putStudent(
      Student(id: student.id, name: student.name, classId: classId),
    );
  }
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
    await db.collection('users').doc(_ali.id).set({
      'title': _ali.title,
      'name': _ali.name,
      'role': 'teacher',
      'classIds': _ali.classIds,
    });
  }

  @override
  late final TeacherService teachers = FirestoreTeacherService(firestore: db);

  @override
  Future<void> putRegister(AttendanceRegister register) =>
      db.collection('attendance').doc(register.id).set(register.toMap());

  @override
  Future<void> putStudent(Student student) =>
      db.collection('students').doc(student.id).set(student.toMap());

  @override
  Future<void> transfer(String studentId, String classId) =>
      db.collection('students').doc(studentId).update({'classId': classId});

  @override
  late final SchoolAdminService service = FirestoreSchoolAdminService(
    firestore: db,
    currentUid: () => _admin,
  );

  @override
  late final ClassService reader = FirestoreClassService(firestore: db);

  @override
  Future<SchoolClass?> storedClass(String id) async {
    final data = (await db.collection('classes').doc(id).get()).data();
    return data == null ? null : SchoolClass.fromMap(id, data);
  }

  @override
  Future<Student?> storedStudent(String id) async {
    final data = (await db.collection('students').doc(id).get()).data();
    return data == null ? null : Student.fromMap(id, data);
  }
}

Matcher _classProblem(ClassNameProblem problem) => throwsA(
  isA<ClassValidationException>()
      .having((e) => e.problem, 'problem', problem)
      .having((e) => e.message, 'message', problem.message),
);

Matcher _classInUse(ClassInUse reason) => throwsA(
  isA<ClassInUseException>()
      .having((e) => e.reason, 'reason', reason)
      .having((e) => e.message, 'message', reason.message),
);

Matcher _fieldErrors(Map<String, Object> errors) => throwsA(
  isA<StudentValidationException>().having(
    (e) => e.fieldErrors,
    'fieldErrors',
    errors,
  ),
);

void main() {
  group('class names', () {
    test('are trimmed', () {
      expect(checkClassName('  6 Gemilang ', _classes), '6 Gemilang');
    });

    test('must be 2 to 30 characters', () {
      expect(checkClassName('6A', _classes), '6A');
      expect(checkClassName('x' * 30, _classes), hasLength(30));
      expect(
        () => checkClassName('', _classes),
        _classProblem(ClassNameProblem.empty),
      );
      expect(
        () => checkClassName('   ', _classes),
        _classProblem(ClassNameProblem.empty),
      );
      expect(
        () => checkClassName(' 6 ', _classes),
        _classProblem(ClassNameProblem.tooShort),
      );
      expect(
        () => checkClassName('x' * 31, _classes),
        _classProblem(ClassNameProblem.tooLong),
      );
    });

    test('must not be taken, ignoring case and spaces', () {
      expect(
        () => checkClassName(' 5 BIJAK ', _classes),
        _classProblem(ClassNameProblem.duplicate),
      );
      expect(isClassNameTaken('1 amanah', _classes), isTrue);
      expect(isClassNameTaken('5 Bijak Baru', _classes), isFalse);
    });

    test('a class may keep its own name in another case', () {
      expect(
        checkClassName('5 BIJAK', _classes, exceptId: '5-bijak'),
        '5 BIJAK',
      );
      expect(
        () => checkClassName('1 Amanah', _classes, exceptId: '5-bijak'),
        _classProblem(ClassNameProblem.duplicate),
      );
    });

    test('the form shows the same length messages as the service', () {
      expect(validateClassName(''), ClassNameProblem.empty.message);
      expect(validateClassName('A'), ClassNameProblem.tooShort.message);
      expect(validateClassName('x' * 31), ClassNameProblem.tooLong.message);
      expect(validateClassName('5 Bijak'), isNull);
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
      late SchoolAdminService admin;
      setUp(() async {
        world = await create();
        admin = world.service;
      });

      group('classes', () {
        test('adds a class with no class teacher', () async {
          final (:id, :result) = await admin.addClass('  6 Gemilang ');
          expect(result, SaveResult.sent);
          expect(
            await world.storedClass(id),
            SchoolClass(id: id, name: '6 Gemilang'),
          );
          expect((await world.reader.watchClasses().first).map((c) => c.name), [
            '1 Amanah',
            '5 Bijak',
            '6 Gemilang',
          ]);
        });

        test('an invalid or taken name adds nothing', () async {
          for (final (bad, problem) in [
            ('', ClassNameProblem.empty),
            ('A', ClassNameProblem.tooShort),
            ('x' * 31, ClassNameProblem.tooLong),
            ('5 bijak', ClassNameProblem.duplicate),
            (' 1 AMANAH ', ClassNameProblem.duplicate),
          ]) {
            await expectLater(
              admin.addClass(bad),
              _classProblem(problem),
              reason: bad,
            );
          }
          expect(await world.reader.watchClasses().first, hasLength(2));
        });

        test('renames a class, keeping its class teacher', () async {
          expect(
            await admin.renameClass('5-bijak', ' 5 Bestari '),
            SaveResult.sent,
          );
          expect(
            await world.storedClass('5-bijak'),
            const SchoolClass(
              id: '5-bijak',
              name: '5 Bestari',
              teacherId: 'ali',
            ),
          );
        });

        test(
          'a class may be renamed to its own name in another case',
          () async {
            await admin.renameClass('5-bijak', '5 BIJAK');
            expect((await world.storedClass('5-bijak'))!.name, '5 BIJAK');
          },
        );

        test('renaming to a taken or invalid name changes nothing', () async {
          await expectLater(
            admin.renameClass('5-bijak', '1 amanah'),
            _classProblem(ClassNameProblem.duplicate),
          );
          await expectLater(
            admin.renameClass('5-bijak', 'B'),
            _classProblem(ClassNameProblem.tooShort),
          );
          expect((await world.storedClass('5-bijak'))!.name, '5 Bijak');
        });

        test('renaming a missing class is reported', () async {
          await expectLater(
            admin.renameClass('9-missing', '9 Cahaya'),
            throwsA(
              isA<ClassNotFoundException>().having(
                (e) => e.classId,
                'classId',
                '9-missing',
              ),
            ),
          );
          expect(await world.storedClass('9-missing'), isNull);
        });
      });

      group('deleting a student', () {
        test('is allowed when there is no attendance', () async {
          // Another student's marks do not count.
          await world.putRegister(_register('5-bijak', ['b2']));
          await admin.deleteStudent('b1');
          expect(await world.storedStudent('b1'), isNull);
          expect(await world.storedStudent('b2'), isNotNull);
        });

        test('is allowed for an archived student with no attendance', () async {
          await admin.deleteStudent('b2');
          expect(await world.storedStudent('b2'), isNull);
        });

        test('is refused when there is attendance', () async {
          await world.putRegister(_register('5-bijak', ['b1']));
          await expectLater(
            admin.deleteStudent('b1'),
            throwsA(isA<StudentHasAttendanceException>()),
          );
          expect(await world.storedStudent('b1'), isNotNull);
        });

        test("is refused for a transferred student whose marks are only in "
            "the old class's registers", () async {
          await world.putRegister(_register('5-bijak', ['b1', 'b2']));
          await world.transfer('b1', '1-amanah');
          // The new class has a register too, without them.
          await world.putRegister(_register('1-amanah', ['other']));
          await expectLater(
            admin.deleteStudent('b1'),
            throwsA(isA<StudentHasAttendanceException>()),
          );
          expect((await world.storedStudent('b1'))!.classId, '1-amanah');
        });

        test('who is missing is reported', () async {
          await expectLater(
            admin.deleteStudent('nobody'),
            throwsA(isA<StudentNotFoundException>()),
          );
        });
      });

      group('deleting a class', () {
        test('is allowed with no students and no registers', () async {
          // Another class's students and registers do not count.
          await world.putRegister(_register('5-bijak', ['b1']));
          await admin.deleteClass('1-amanah');
          expect(await world.storedClass('1-amanah'), isNull);
          expect(await world.storedClass('5-bijak'), isNotNull);
          expect(await _aliClassIds(world), ['5-bijak']);
        });

        test('takes it from its class teacher, who keeps others', () async {
          await world.teachers.assignClassTeacher(
            classId: '1-amanah',
            teacherId: 'ali',
          );
          expect(await _aliClassIds(world), ['5-bijak', '1-amanah']);
          await admin.deleteClass('1-amanah');
          expect(await world.storedClass('1-amanah'), isNull);
          expect(await _aliClassIds(world), ['5-bijak']);
        });

        test('is refused when it has an active student', () async {
          await admin.deleteStudent('b2');
          await expectLater(
            admin.deleteClass('5-bijak'),
            _classInUse(ClassInUse.students),
          );
          expect((await world.storedClass('5-bijak'))!.teacherId, 'ali');
          expect(await _aliClassIds(world), ['5-bijak']);
        });

        test('is refused when it has only archived students', () async {
          await admin.deleteStudent('b1');
          await expectLater(
            admin.deleteClass('5-bijak'),
            _classInUse(ClassInUse.students),
          );
          expect(await world.storedClass('5-bijak'), isNotNull);
        });

        test('is refused when it has registers, with no students', () async {
          await world.putRegister(_register('1-amanah', ['gone']));
          await expectLater(
            admin.deleteClass('1-amanah'),
            _classInUse(ClassInUse.registers),
          );
          expect(await world.storedClass('1-amanah'), isNotNull);
        });

        test('that is missing is reported', () async {
          await expectLater(
            admin.deleteClass('9-missing'),
            throwsA(isA<ClassNotFoundException>()),
          );
        });
      });

      group('students', () {
        test(
          'adds an active student to any class, recording the admin',
          () async {
            final (:id, :result) = await admin.addStudent(
              '1-amanah',
              name: ' Zara Sofea ',
              guardianName: ' Johari bin Talib ',
              guardianPhone: '012-345 6789',
            );
            expect(result, SaveResult.sent);
            final student = (await world.storedStudent(id))!;
            expect(student.name, 'Zara Sofea');
            expect(student.classId, '1-amanah');
            expect(student.guardianName, 'Johari bin Talib');
            expect(student.guardianPhone, '+60123456789');
            expect(student.status, StudentStatus.active);
            expect(student.updatedBy, _admin);
            expect(student.updatedAt, isNotNull);
            expect(
              (await world.reader.watchStudents('1-amanah').first).map(
                (s) => s.id,
              ),
              [id],
            );
          },
        );

        test('invalid details or a missing class add nothing', () async {
          await expectLater(
            admin.addStudent(
              '5-bijak',
              name: '',
              guardianName: 'Abu',
              guardianPhone: '12345',
            ),
            _fieldErrors({
              'name': 'Please enter the student’s name.',
              'guardianPhone':
                  'Please enter a Malaysian phone number, e.g. 012-345 6789.',
            }),
          );
          await expectLater(
            admin.addStudent(
              '9-missing',
              name: 'Zara Sofea',
              guardianName: 'Johari bin Talib',
              guardianPhone: '0123456789',
            ),
            throwsA(isA<ClassNotFoundException>()),
          );
          expect(
            await world.reader.watchStudents('5-bijak').first,
            hasLength(2),
          );
          expect(await world.reader.watchStudents('9-missing').first, isEmpty);
        });

        test('edits name and guardian, never the class', () async {
          await admin.updateStudent(
            'b1',
            name: 'Aisyah binti Kamal Ariff',
            guardianName: 'Kamal bin Yusof',
            guardianPhone: '+60 19-876 5432',
          );
          final student = (await world.storedStudent('b1'))!;
          expect(student.name, 'Aisyah binti Kamal Ariff');
          expect(student.guardianPhone, '+60198765432');
          expect(student.classId, '5-bijak');
          expect(student.status, StudentStatus.active);
          expect(student.updatedBy, _admin);
          expect(student.updatedAt, isNotNull);
        });

        test('an invalid edit changes nothing', () async {
          await expectLater(
            admin.updateStudent(
              'b1',
              name: 'Aisyah',
              guardianName: 'Kamal bin Yusof',
              guardianPhone: '0123',
            ),
            _fieldErrors({
              'guardianPhone':
                  'Please enter a Malaysian phone number, e.g. 012-345 6789.',
            }),
          );
          expect(
            (await world.storedStudent('b1'))!.guardianPhone,
            '+60120000001',
          );
        });

        test('archives and restores, keeping the student', () async {
          await admin.archiveStudent('b1');
          var student = (await world.storedStudent('b1'))!;
          expect(student.status, StudentStatus.archived);
          expect(student.updatedBy, _admin);
          await admin.restoreStudent('b2');
          student = (await world.storedStudent('b2'))!;
          expect(student.status, StudentStatus.active);
          expect(student.name, 'Bella Tiong');
          expect(student.classId, '5-bijak');
        });

        test('a missing student is reported', () async {
          for (final change in [
            () => admin.archiveStudent('nobody'),
            () => admin.restoreStudent('nobody'),
            () => admin.updateStudent(
              'nobody',
              name: 'Zara Sofea',
              guardianName: 'Johari bin Talib',
              guardianPhone: '0123456789',
            ),
          ]) {
            await expectLater(
              change(),
              throwsA(
                isA<StudentNotFoundException>().having(
                  (e) => e.studentId,
                  'studentId',
                  'nobody',
                ),
              ),
            );
          }
          expect(await world.storedStudent('nobody'), isNull);
        });

        test('a past student is not counted, and is locked', () async {
          await world.putStudent(_past);
          expect(await world.reader.watchActiveStudentCounts().first, {
            '5-bijak': 1,
          });
          for (final change in [
            () => admin.archiveStudent('b9'),
            () => admin.restoreStudent('b9'),
            () => admin.updateStudent(
              'b9',
              name: 'Gopal',
              guardianName: 'Raj Kumar',
              guardianPhone: '0123456789',
            ),
          ]) {
            await expectLater(
              change(),
              throwsA(
                isA<StudentGraduatedException>().having(
                  (e) => e.studentId,
                  'studentId',
                  'b9',
                ),
              ),
            );
          }
          expect(await world.storedStudent('b9'), _past);
        });

        test('active counts follow changes', () async {
          expect(await world.reader.watchActiveStudentCounts().first, {
            '5-bijak': 1,
          });
          await admin.restoreStudent('b2');
          await admin.addStudent(
            '1-amanah',
            name: 'Zara Sofea',
            guardianName: 'Johari bin Talib',
            guardianPhone: '0123456789',
          );
          expect(await world.reader.watchActiveStudentCounts().first, {
            '5-bijak': 2,
            '1-amanah': 1,
          });
        });

        test('lists update live', () async {
          final counts = world.reader
              .watchStudents('5-bijak')
              .map((l) => l.length)
              .take(2)
              .toList();
          await Future<void>.delayed(Duration.zero);
          await admin.addStudent(
            '5-bijak',
            name: 'Zara Sofea',
            guardianName: 'Johari bin Talib',
            guardianPhone: '0123456789',
          );
          expect(await counts, [2, 3]);
        });
      });
    });
  }

  group('Firestore documents', () {
    late FakeFirebaseFirestore db;
    late SchoolAdminService admin;
    setUp(() async {
      final world = _FirestoreWorld();
      await world.seed();
      db = world.db;
      admin = world.service;
    });

    test('a new class is exactly a name and no class teacher', () async {
      final (:id, result: _) = await admin.addClass('6 Gemilang');
      expect((await db.collection('classes').doc(id).get()).data(), {
        'name': '6 Gemilang',
        'teacherId': null,
      });
    });

    test('a rename writes only the name', () async {
      await admin.renameClass('5-bijak', '5 Bestari');
      expect((await db.collection('classes').doc('5-bijak').get()).data(), {
        'name': '5 Bestari',
        'teacherId': 'ali',
      });
    });

    test('a new student has exactly the fields the rules require', () async {
      final (:id, result: _) = await admin.addStudent(
        '1-amanah',
        name: 'Zara Sofea',
        guardianName: 'Johari bin Talib',
        guardianPhone: '012-345 6789',
      );
      final data = (await db.collection('students').doc(id).get()).data()!;
      expect(data.keys.toSet(), {
        'name',
        'classId',
        'guardianName',
        'guardianPhone',
        'status',
        'updatedAt',
        'updatedBy',
      });
      expect(data['status'], 'active');
      expect(data['updatedBy'], _admin);
    });
  });

  group('fake', () {
    late FakeSchoolAdminService service;
    setUp(() {
      final classes = FakeClassService(classes: _classes, students: _students);
      service = FakeSchoolAdminService(
        classes: classes,
        attendance: FakeAttendanceService(),
        teachers: FakeTeacherService(classes: classes, teachers: [_ali]),
        currentUid: () => _admin,
        now: () => _now,
      );
    });

    test('records changes, with new IDs', () async {
      final added = await service.addClass('6 Gemilang');
      await service.archiveStudent('b1');
      expect(service.changes, [('addClass', added.id), ('archive', 'b1')]);
    });

    test('offline: saved, but reported as queued', () async {
      service.offline = true;
      expect(await service.archiveStudent('b1'), SaveResult.queued);
      expect(service.classes.student('b1')!.status, StudentStatus.archived);
    });

    test('a write error changes nothing', () async {
      service.writeError = Exception('offline');
      await expectLater(service.addClass('6 Gemilang'), throwsException);
      expect(service.classes.classes, hasLength(2));
      expect(service.changes, isEmpty);
    });
  });
}
