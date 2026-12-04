import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/data/mock_attendance.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/teacher.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';

import 'fakes/fake_class_service.dart';
import 'fakes/fake_teacher_service.dart';

const _ali = Teacher(
  id: 'ali',
  title: 'Mr.',
  name: 'Ali Contoh',
  classIds: ['4-cemerlang'],
);
const _tan = Teacher(id: 'tan', title: 'Ms.', name: 'Tan Contoh');
const _classes = [
  SchoolClass(id: '4-cemerlang', name: '4 Cemerlang', teacherId: 'ali'),
  SchoolClass(id: '5-bijak', name: '5 Bijak'),
];

/// The same scenarios run against each implementation, through these
/// accessors, so the in-app sample behaves exactly like Firestore.
abstract class _World {
  TeacherService get service;
  Future<String?> teacherOf(String classId);
  Future<List<String>?> classIdsOf(String uid);
  Future<void> deleteTeacher(String uid);
}

class _InMemoryWorld implements _World {
  _InMemoryWorld() {
    classes = FakeClassService(classes: _classes);
    teachers = FakeTeacherService(classes: classes, teachers: [_ali, _tan]);
  }

  late final InMemoryClassService classes;
  late final FakeTeacherService teachers;

  @override
  TeacherService get service => teachers;

  @override
  Future<String?> teacherOf(String classId) async =>
      classes[classId]?.teacherId;

  @override
  Future<List<String>?> classIdsOf(String uid) async => teachers[uid]?.classIds;

  @override
  Future<void> deleteTeacher(String uid) async => teachers.removeTeacher(uid);
}

class _FirestoreWorld implements _World {
  _FirestoreWorld() : db = FakeFirebaseFirestore();

  final FakeFirebaseFirestore db;

  Future<void> seed() async {
    for (final c in _classes) {
      await db.collection('classes').doc(c.id).set(c.toMap());
    }
    for (final t in [_ali, _tan]) {
      await db.collection('users').doc(t.id).set({
        'title': t.title,
        'name': t.name,
        'email': '${t.id}@example.com',
        'role': 'teacher',
        'classIds': t.classIds,
      });
    }
    await db.collection('users').doc('admin').set({
      'title': 'Mr.',
      'name': 'Admin Contoh',
      'role': 'admin',
      'classIds': <String>[],
    });
  }

  @override
  late final TeacherService service = FirestoreTeacherService(firestore: db);

  @override
  Future<String?> teacherOf(String classId) async {
    final data = (await db.collection('classes').doc(classId).get()).data();
    return data == null ? null : SchoolClass.fromMap(classId, data).teacherId;
  }

  @override
  Future<List<String>?> classIdsOf(String uid) async {
    final data = (await db.collection('users').doc(uid).get()).data();
    return data == null ? null : Teacher.fromMap(uid, data).classIds;
  }

  @override
  Future<void> deleteTeacher(String uid) =>
      db.collection('users').doc(uid).delete();
}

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

      test('lists teachers by name', () async {
        final teachers = await world.service.watchTeachers().first;
        // Admins are not teachers.
        expect(teachers.map((t) => t.displayName), [
          'Mr. Ali Contoh',
          'Ms. Tan Contoh',
        ]);
        expect(teachers.first.classIds, ['4-cemerlang']);
      });

      test('assigns a class with no class teacher', () async {
        await world.service.assignClassTeacher(
          classId: '5-bijak',
          teacherId: 'tan',
        );
        expect(await world.teacherOf('5-bijak'), 'tan');
        expect(await world.classIdsOf('tan'), ['5-bijak']);
        // Nobody else is touched.
        expect(await world.classIdsOf('ali'), ['4-cemerlang']);
      });

      test('a teacher may have several classes', () async {
        await world.service.assignClassTeacher(
          classId: '5-bijak',
          teacherId: 'ali',
        );
        expect(
          await world.classIdsOf('ali'),
          unorderedEquals(['4-cemerlang', '5-bijak']),
        );
      });

      test(
        'reassigning moves the class: the previous teacher loses it',
        () async {
          await world.service.assignClassTeacher(
            classId: '4-cemerlang',
            teacherId: 'tan',
          );
          expect(await world.teacherOf('4-cemerlang'), 'tan');
          expect(await world.classIdsOf('tan'), ['4-cemerlang']);
          expect(await world.classIdsOf('ali'), isEmpty);
        },
      );

      test('assigning the current teacher changes nothing', () async {
        await world.service.assignClassTeacher(
          classId: '4-cemerlang',
          teacherId: 'ali',
        );
        expect(await world.teacherOf('4-cemerlang'), 'ali');
        expect(await world.classIdsOf('ali'), ['4-cemerlang']);
      });

      test('removes the class teacher, who loses the class', () async {
        await world.service.removeClassTeacher('4-cemerlang');
        expect(await world.teacherOf('4-cemerlang'), isNull);
        expect(await world.classIdsOf('ali'), isEmpty);
      });

      test('removing from a class with no teacher changes nothing', () async {
        await world.service.removeClassTeacher('5-bijak');
        expect(await world.teacherOf('5-bijak'), isNull);
        expect(await world.classIdsOf('ali'), ['4-cemerlang']);
        expect(await world.classIdsOf('tan'), isEmpty);
      });

      test('a deleted previous teacher does not block reassigning', () async {
        await world.deleteTeacher('ali');
        await world.service.assignClassTeacher(
          classId: '4-cemerlang',
          teacherId: 'tan',
        );
        expect(await world.teacherOf('4-cemerlang'), 'tan');
        await world.service.removeClassTeacher('4-cemerlang');
        expect(await world.teacherOf('4-cemerlang'), isNull);
      });

      test('fails clearly for a missing class or teacher', () async {
        await expectLater(
          world.service.assignClassTeacher(classId: 'gone', teacherId: 'tan'),
          throwsA(AssignmentException.classGone),
        );
        await expectLater(
          world.service.assignClassTeacher(
            classId: '5-bijak',
            teacherId: 'nobody',
          ),
          throwsA(AssignmentException.teacherGone),
        );
        await expectLater(
          world.service.removeClassTeacher('gone'),
          throwsA(AssignmentException.classGone),
        );
        // A failed assignment changes nothing.
        expect(await world.teacherOf('5-bijak'), isNull);
      });

      test('the teacher list updates live', () async {
        final lists = world.service
            .watchTeachers()
            .map((teachers) => {for (final t in teachers) t.id: t.classIds})
            .take(2)
            .toList();
        await Future<void>.delayed(Duration.zero);
        await world.service.assignClassTeacher(
          classId: '4-cemerlang',
          teacherId: 'tan',
        );
        final [before, after] = await lists;
        expect(before['tan'], isEmpty);
        expect(after['tan'], ['4-cemerlang']);
        expect(after['ali'], isEmpty);
      });
    });
  }

  test('Firestore: an admin cannot be made a class teacher', () async {
    final world = _FirestoreWorld();
    await world.seed();
    await expectLater(
      world.service.assignClassTeacher(classId: '5-bijak', teacherId: 'admin'),
      throwsA(AssignmentException.teacherGone),
    );
  });

  test('Firestore: Remove writes null, not a deleted field', () async {
    final world = _FirestoreWorld();
    await world.seed();
    await world.service.removeClassTeacher('4-cemerlang');
    final data = (await world.db.doc('classes/4-cemerlang').get()).data()!;
    expect(data.containsKey('teacherId'), isTrue);
    expect(data['teacherId'], isNull);
  });

  test(
    'in memory: assigning updates the class list other screens see',
    () async {
      final world = _InMemoryWorld();
      final classes = world.classes.watchClasses().take(2).toList();
      await Future<void>.delayed(Duration.zero);
      await world.service.assignClassTeacher(
        classId: '5-bijak',
        teacherId: 'tan',
      );
      final [_, after] = await classes;
      expect(after.firstWhere((c) => c.id == '5-bijak').teacherId, 'tan');
    },
  );

  test('the in-app sample is consistent both ways', () {
    for (final teacher in MockAttendance.teachers) {
      expect(teacher.classIds.toSet(), {
        for (final c in MockAttendance.classes)
          if (c.teacherId == teacher.id) c.id,
      }, reason: teacher.displayName);
    }
    for (final c in MockAttendance.classes.where((c) => c.isAssigned)) {
      expect(
        MockAttendance.teachers.map((t) => t.id),
        contains(c.teacherId),
        reason: c.name,
      );
    }
    // The sample includes a teacher with no class and a class with no
    // teacher, so both states can be tried.
    expect(
      MockAttendance.teachers.where((t) => t.classIds.isEmpty),
      isNotEmpty,
    );
    expect(MockAttendance.classes.where((c) => !c.isAssigned), isNotEmpty);
  });
}
