import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/teacher.dart';
import 'package:sts_kehadiran/services/my_classes_service.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';

import 'fakes/fake_class_service.dart';
import 'fakes/fake_my_classes_service.dart';

const _classes = [
  SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 'ali'),
  SchoolClass(id: '4-cerdik', name: '4 cerdik', teacherId: 'ali'),
  SchoolClass(id: '5-mesra', name: '5 Mesra', teacherId: 'tan'),
  SchoolClass(id: '1-amanah', name: '1 Amanah'),
];

/// The same scenarios run against each implementation, so the in-app
/// sample behaves like Firestore.
abstract class _World {
  MyClassesService serviceFor(String uid);

  /// An admin making [teacherId] the class teacher of [classId].
  Future<void> assign(String classId, String teacherId);
}

class _InMemoryWorld implements _World {
  final classes = FakeClassService(classes: _classes);

  @override
  MyClassesService serviceFor(String uid) =>
      InMemoryMyClassesService(classes: classes, currentUid: () => uid);

  @override
  Future<void> assign(String classId, String teacherId) =>
      InMemoryTeacherService(
        classes: classes,
        teachers: [Teacher(id: teacherId, name: teacherId)],
      ).assignClassTeacher(classId: classId, teacherId: teacherId);
}

class _FirestoreWorld implements _World {
  final db = FakeFirebaseFirestore();

  Future<void> seed() async {
    for (final c in _classes) {
      await db.collection('classes').doc(c.id).set(c.toMap());
    }
  }

  @override
  MyClassesService serviceFor(String uid) =>
      FirestoreMyClassesService(firestore: db, currentUid: () => uid);

  @override
  Future<void> assign(String classId, String teacherId) =>
      db.collection('classes').doc(classId).update({'teacherId': teacherId});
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

      test('lists only the teacher\'s own classes, by name', () async {
        final classes = await world.serviceFor('ali').watchMyClasses().first;
        expect(classes.map((c) => c.name), ['4 cerdik', '5 Bijak']);
      });

      test('a teacher with no class sees an empty list', () async {
        expect(await world.serviceFor('lee').watchMyClasses().first, isEmpty);
      });

      test('another teacher\'s classes are not listed', () async {
        final classes = await world.serviceFor('tan').watchMyClasses().first;
        expect(classes.map((c) => c.id), ['5-mesra']);
      });

      test('emits again when an admin assigns a class', () async {
        final lists = world
            .serviceFor('tan')
            .watchMyClasses()
            .map((list) => list.map((c) => c.id).toList())
            .take(2)
            .toList();
        await Future<void>.delayed(Duration.zero);
        await world.assign('1-amanah', 'tan');
        expect(await lists, [
          ['5-mesra'],
          ['1-amanah', '5-mesra'],
        ]);
      });
    });
  }

  group('fake', () {
    late FakeMyClassesService service;
    setUp(
      () => service = FakeMyClassesService(
        classes: FakeClassService(classes: _classes),
        currentUid: () => 'ali',
      ),
    );

    test('can be held loading', () async {
      service.loading = true;
      final first = service.watchMyClasses().first;
      expect(
        await first.timeout(
          const Duration(milliseconds: 50),
          onTimeout: () => const [],
        ),
        isEmpty,
      );
    });

    test('can fail', () {
      service.watchError = StateError('offline');
      expect(service.watchMyClasses().first, throwsStateError);
    });

    test('asks for the uid each time, so a new sign-in is followed', () async {
      var uid = 'ali';
      final service = InMemoryMyClassesService(
        classes: FakeClassService(classes: _classes),
        currentUid: () => uid,
      );
      expect(await service.watchMyClasses().first, hasLength(2));
      uid = 'tan';
      expect((await service.watchMyClasses().first).single.id, '5-mesra');
    });
  });
}
