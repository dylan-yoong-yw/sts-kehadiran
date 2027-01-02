import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/services/save_result.dart';
import 'package:sts_kehadiran/services/student_service.dart';
import 'package:sts_kehadiran/services/teacher_exceptions.dart';

import 'fakes/fake_class_service.dart';
import 'fakes/fake_student_service.dart';

const _classes = [
  SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 'ali'),
  SchoolClass(id: '5-mesra', name: '5 Mesra', teacherId: 'tan'),
];

const _students = [
  Student(
    id: 'b1',
    name: 'chong Wei Jie',
    classId: '5-bijak',
    guardianName: 'Chong Kah Wai',
    guardianPhone: '+60120000001',
  ),
  Student(
    id: 'b2',
    name: 'Aisyah binti Kamal',
    classId: '5-bijak',
    guardianName: 'Kamal bin Yusof',
    guardianPhone: '+60120000002',
  ),
  Student(
    id: 'b3',
    name: 'Bella Tiong',
    classId: '5-bijak',
    guardianName: 'Tiong Hui Ling',
    guardianPhone: '+60120000003',
    status: StudentStatus.archived,
  ),
  Student(
    id: 'm1',
    name: 'Emily Chua',
    classId: '5-mesra',
    guardianName: 'Chua Lay Kim',
    guardianPhone: '+60120000004',
  ),
];

final _now = DateTime(2026, 10, 21, 7, 30);

/// Graduated from 5 Bijak in a year-end promotion.
const _past = Student(
  id: 'b9',
  name: 'Gopal Raj',
  classId: '5-bijak',
  guardianName: 'Raj Kumar',
  guardianPhone: '+60120000009',
  status: StudentStatus.pastStudent,
);

/// The same scenarios run against each implementation, so the in-app
/// sample behaves like Firestore.
abstract class _World {
  StudentService serviceFor(String uid);

  /// The stored student, read the way the admin's screens read it.
  Future<Student?> stored(String id);

  /// Stores [student] directly.
  Future<void> put(Student student);
}

class _InMemoryWorld implements _World {
  final classes = FakeClassService(classes: _classes, students: _students);

  @override
  StudentService serviceFor(String uid) => InMemoryStudentService(
    classes: classes,
    currentUid: () => uid,
    now: () => _now,
  );

  @override
  Future<Student?> stored(String id) async => classes.student(id);

  @override
  Future<void> put(Student student) async => classes.putStudent(student);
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
  StudentService serviceFor(String uid) =>
      FirestoreStudentService(firestore: db, currentUid: () => uid);

  @override
  Future<Student?> stored(String id) async {
    final data = (await db.collection('students').doc(id).get()).data();
    return data == null ? null : Student.fromMap(id, data);
  }

  @override
  Future<void> put(Student student) =>
      db.collection('students').doc(student.id).set(student.toMap());
}

Matcher _fieldErrors(Map<String, Object> errors) => throwsA(
  isA<StudentValidationException>().having(
    (e) => e.fieldErrors,
    'fieldErrors',
    errors,
  ),
);

void main() {
  group('Firestore fields', () {
    const details = (
      name: 'Ali',
      guardianName: 'Abu',
      guardianPhone: '+60123456789',
    );

    test('a new student is active and records who and when', () {
      expect(
        newStudentFields(
          classId: '5-bijak',
          details: details,
          uid: 'ali',
          at: 'SERVER_TIME',
        ),
        {
          'name': 'Ali',
          'classId': '5-bijak',
          'guardianName': 'Abu',
          'guardianPhone': '+60123456789',
          'status': 'active',
          'updatedAt': 'SERVER_TIME',
          'updatedBy': 'ali',
        },
      );
    });

    test('an edit never includes classId', () {
      final update = studentDetailsUpdate(
        details: details,
        uid: 'ali',
        at: 'SERVER_TIME',
      );
      expect(update.keys, isNot(contains('classId')));
      expect(update, {
        'name': 'Ali',
        'guardianName': 'Abu',
        'guardianPhone': '+60123456789',
        'updatedAt': 'SERVER_TIME',
        'updatedBy': 'ali',
      });
    });

    test('archive and restore change only status, updatedAt, updatedBy', () {
      expect(
        studentStatusUpdate(
          status: StudentStatus.archived,
          uid: 'ali',
          at: 'SERVER_TIME',
        ),
        {'status': 'archived', 'updatedAt': 'SERVER_TIME', 'updatedBy': 'ali'},
      );
    });
  });

  group('checkStudentDetails', () {
    test('trims names and stores the phone in one form', () {
      expect(
        checkStudentDetails(
          name: '  Siti Hajar  ',
          guardianName: ' Rahman bin Ali ',
          guardianPhone: '012-345 6789',
        ),
        (
          name: 'Siti Hajar',
          guardianName: 'Rahman bin Ali',
          guardianPhone: '+60123456789',
        ),
      );
    });

    test('names every wrong field', () {
      expect(
        () => checkStudentDetails(
          name: '   ',
          guardianName: '',
          guardianPhone: '12345',
        ),
        _fieldErrors({
          'name': 'Please enter the student’s name.',
          'guardianName': 'Please enter the parent or guardian’s name.',
          'guardianPhone':
              'Please enter a Malaysian phone number, e.g. 012-345 6789.',
        }),
      );
    });

    test('names may be up to 100 characters', () {
      expect(
        checkStudentDetails(
          name: 'a' * 100,
          guardianName: 'b' * 100,
          guardianPhone: '0123456789',
        ).name,
        hasLength(100),
      );
      expect(
        () => checkStudentDetails(
          name: 'a' * 101,
          guardianName: 'b' * 101,
          guardianPhone: '0123456789',
        ),
        _fieldErrors({
          'name': 'Name must be 100 characters or fewer.',
          'guardianName': 'Name must be 100 characters or fewer.',
        }),
      );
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
      late StudentService ali;
      setUp(() async {
        world = await create();
        ali = world.serviceFor('ali');
      });

      test('lists active students by name, archived only on request', () async {
        final active = await ali.watchStudents('5-bijak').first;
        expect(active.map((s) => s.id), ['b2', 'b1']);
        final all = await ali
            .watchStudents('5-bijak', includeArchived: true)
            .first;
        expect(all.map((s) => s.id), ['b2', 'b3', 'b1']);
      });

      test('adds an active student with tidy details', () async {
        final (:id, :result) = await ali.addStudent(
          '5-bijak',
          name: ' Zara Sofea ',
          guardianName: 'Johari bin Talib',
          guardianPhone: '+60 12-000 0999',
        );
        expect(result, SaveResult.sent);
        final student = (await world.stored(id))!;
        expect(student.name, 'Zara Sofea');
        expect(student.classId, '5-bijak');
        expect(student.guardianPhone, '+60120000999');
        expect(student.status, StudentStatus.active);
        expect(student.updatedBy, 'ali');
        expect(student.updatedAt, isNotNull);
        expect(
          (await ali.watchStudents('5-bijak').first).map((s) => s.id),
          contains(id),
        );
      });

      test('adding with invalid details writes nothing', () async {
        await expectLater(
          ali.addStudent(
            '5-bijak',
            name: '',
            guardianName: 'Abu',
            guardianPhone: '0123456789',
          ),
          _fieldErrors({'name': 'Please enter the student’s name.'}),
        );
        expect(await ali.watchStudents('5-bijak').first, hasLength(2));
      });

      test('updates name and guardian, never the class', () async {
        await ali.updateStudent(
          'b1',
          name: 'Chong Wei Jie',
          guardianName: 'Chong Kah Wai',
          guardianPhone: '019-876 5432',
        );
        final student = (await world.stored('b1'))!;
        expect(student.name, 'Chong Wei Jie');
        expect(student.guardianPhone, '+60198765432');
        expect(student.classId, '5-bijak');
        expect(student.updatedBy, 'ali');
        expect(student.updatedAt, isNotNull);
      });

      test('archives and restores, keeping the student', () async {
        await ali.archiveStudent('b1');
        expect((await world.stored('b1'))!.status, StudentStatus.archived);
        expect((await ali.watchStudents('5-bijak').first).map((s) => s.id), [
          'b2',
        ]);
        await ali.restoreStudent('b1');
        final restored = (await world.stored('b1'))!;
        expect(restored.status, StudentStatus.active);
        expect(restored.name, 'chong Wei Jie');
        expect(restored.updatedBy, 'ali');
      });

      test('a past student is not listed as active, and is locked', () async {
        await world.put(_past);
        expect((await ali.watchStudents('5-bijak').first).map((s) => s.id), [
          'b2',
          'b1',
        ]);
        expect(
          (await ali.watchStudents('5-bijak', includeArchived: true).first).map(
            (s) => s.id,
          ),
          contains('b9'),
        );
        for (final change in [
          () => ali.archiveStudent('b9'),
          () => ali.restoreStudent('b9'),
          () => ali.updateStudent(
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
        expect(await world.stored('b9'), _past);
      });

      test('another teacher\'s class or student is refused', () async {
        await expectLater(
          ali.addStudent(
            '5-mesra',
            name: 'X',
            guardianName: 'Y',
            guardianPhone: '0123456789',
          ),
          throwsA(isA<NotYourClassException>()),
        );
        await expectLater(
          ali.updateStudent(
            'm1',
            name: 'X',
            guardianName: 'Y',
            guardianPhone: '0123456789',
          ),
          throwsA(isA<NotYourClassException>()),
        );
        await expectLater(
          ali.archiveStudent('m1'),
          throwsA(isA<NotYourClassException>()),
        );
        expect((await world.stored('m1'))!.status, StudentStatus.active);
        expect((await world.stored('m1'))!.name, 'Emily Chua');
      });

      test('a missing student is reported', () async {
        await expectLater(
          ali.restoreStudent('nobody'),
          throwsA(
            isA<StudentNotFoundException>().having(
              (e) => e.studentId,
              'studentId',
              'nobody',
            ),
          ),
        );
      });

      test('the list updates live', () async {
        final counts = ali
            .watchStudents('5-bijak')
            .map((l) => l.length)
            .take(2)
            .toList();
        await Future<void>.delayed(Duration.zero);
        await ali.archiveStudent('b2');
        expect(await counts, [2, 1]);
      });
    });
  }

  group('fake', () {
    late FakeStudentService service;
    setUp(() {
      service = FakeStudentService(
        classes: FakeClassService(classes: _classes, students: _students),
        currentUid: () => 'ali',
        now: () => _now,
      );
    });

    test('offline: saved, but reported as queued', () async {
      service.offline = true;
      final added = await service.addStudent(
        '5-bijak',
        name: 'New',
        guardianName: 'Guardian',
        guardianPhone: '0120000123',
      );
      expect(added.result, SaveResult.queued);
      expect(await service.archiveStudent('b1'), SaveResult.queued);
      expect(service.changes, [('add', '5-bijak'), ('archive', 'b1')]);
    });

    test('in-memory times come from the clock', () async {
      await service.archiveStudent('b1');
      expect(service.classes.student('b1')!.updatedAt, _now);
    });

    test('write errors, gates and stream controls', () async {
      service.writeGate = Completer<void>();
      var done = false;
      final pending = service.restoreStudent('b3').then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      service.writeGate!.complete();
      await pending;

      service.writeError = StateError('boom');
      expect(service.archiveStudent('b1'), throwsStateError);

      service.watchError = StateError('offline');
      expect(service.watchStudents('5-bijak').first, throwsStateError);
    });
  });
}
