import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/year_end_promotion_service.dart';

const _admin = 'admin-1';
const _year = 2026;

/// Every form's Bijak class, and a Form 1 class of its own.
const _classes = {
  'c1': '1 Bijak',
  'c2': '2 Bijak',
  'c3': '3 Bijak',
  'c4': '4 Bijak',
  'c5': '5 Bijak',
};

/// Each student's class and status; names and guardians are invented.
const _students = {
  's1': ('c1', 'active'),
  's2': ('c2', 'active'),
  's3': ('c3', 'active'),
  's4': ('c4', 'active'),
  's5': ('c5', 'active'),
  'left': ('c4', 'archived'),
  'past': ('c5', 'past_student'),
};

void main() {
  late FakeFirebaseFirestore db;
  late YearEndPromotionService service;

  Future<void> putClass(String id, String name) =>
      db.collection('classes').doc(id).set({'name': name, 'teacherId': null});

  Future<void> putStudent(
    String id,
    String classId, [
    String status = 'active',
    Map<String, Object?> more = const {},
  ]) => db.collection('students').doc(id).set({
    'name': 'Student $id',
    'classId': classId,
    'guardianName': 'Guardian $id',
    'guardianPhone': '+60120000001',
    'status': status,
    ...more,
  });

  Future<Map<String, dynamic>> student(String id) async =>
      (await db.collection('students').doc(id).get()).data()!;

  DocumentReference<Map<String, dynamic>> batch(String id) =>
      db.collection('promotion_batches').doc(id);

  Future<Map<String, Map<String, dynamic>>> all(String collection) async => {
    for (final doc in (await db.collection(collection).get()).docs)
      doc.id: doc.data(),
  };

  /// Every student without who last changed them and when.
  Future<Map<String, Map<String, dynamic>>> students() async => {
    for (final MapEntry(:key, :value) in (await all('students')).entries)
      key: {...value}
        ..remove('updatedAt')
        ..remove('updatedBy'),
  };

  Future<String> run() async => service.executePromotion(
    await service.buildDryRunPlan(closingYear: _year),
  );

  setUp(() async {
    db = FakeFirebaseFirestore();
    service = YearEndPromotionService(db, _admin);
    for (final MapEntry(:key, :value) in _classes.entries) {
      await putClass(key, value);
    }
    for (final MapEntry(:key, :value) in _students.entries) {
      await putStudent(key, value.$1, value.$2);
    }
  });

  group('dry run', () {
    test(
      'plans a move up for Forms 1 to 4 and graduation for Form 5',
      () async {
        final plan = await service.buildDryRunPlan(closingYear: _year);
        expect(plan.alreadyPromoted, isFalse);
        expect(plan.missingTargetClasses, isEmpty);
        expect(
          {for (final m in plan.moves) m.studentId: m.toClassId},
          {'s1': 'c2', 's2': 'c3', 's3': 'c4', 's4': 'c5', 's5': null},
        );
        expect(
          plan.moves.where((m) => m.isGraduating).map((m) => m.studentId),
          ['s5'],
        );
        expect(plan.formCounts, {1: 1, 2: 1, 3: 1, 4: 1, 5: 1});
        expect(plan.expectedClassCounts, {
          'c1': 0,
          'c2': 1,
          'c3': 1,
          'c4': 1,
          'c5': 1,
        });
      },
    );

    test('leaves out archived and past students', () async {
      final plan = await service.buildDryRunPlan(closingYear: _year);
      final ids = plan.moves.map((m) => m.studentId);
      expect(ids, isNot(contains('left')));
      expect(ids, isNot(contains('past')));
      expect(plan.totalStudents, 5);
    });

    test('writes nothing', () async {
      final before = await all('students');
      await service.buildDryRunPlan(closingYear: _year);
      expect(await all('students'), before);
      expect(await all('promotion_batches'), isEmpty);
    });

    for (final (from, to) in [
      ('4 Cerdik', '5 Cerdik'),
      ('4A', '5A'),
      ('4 Cerdik', '5Cerdik'),
      ('4Cerdik', '5  cerdik'),
      ('4', '5'),
    ]) {
      test('"$from" moves up to "$to"', () async {
        await putClass('from', from);
        await putClass('to', to);
        await putStudent('x', 'from');
        final plan = await service.buildDryRunPlan(closingYear: _year);
        expect(plan.missingTargetClasses, isEmpty);
        expect(
          plan.moves.singleWhere((m) => m.studentId == 'x').toClassId,
          'to',
        );
      });
    }

    test(
      'a class spelled the same way wins over one spaced differently',
      () async {
        await putClass('z-spaceless', '5Bijak');
        final plan = await service.buildDryRunPlan(closingYear: _year);
        expect(
          plan.moves.singleWhere((m) => m.studentId == 's4').toClassId,
          'c5',
        );
      },
    );

    test('names each missing class once, as it should be created', () async {
      await putClass('c4b', '4 Setia');
      await putClass('c1b', '1Amanah');
      await putStudent('x1', 'c4b');
      await putStudent('x2', 'c4b');
      await putStudent('x3', 'c1b');
      final plan = await service.buildDryRunPlan(closingYear: _year);
      expect(plan.missingTargetClasses, ['2Amanah', '5 Setia']);
    });

    for (final (status, blocked) in [
      ('in_progress', true),
      ('completed', true),
      ('undone', false),
    ]) {
      test('a year whose batch is $status '
          '${blocked ? 'cannot' : 'can'} be run', () async {
        await batch('old').set({'academicYear': _year, 'status': status});
        final plan = await service.buildDryRunPlan(closingYear: _year);
        expect(plan.alreadyPromoted, blocked);
        expect(plan.moves, blocked ? isEmpty : hasLength(5));
        // Another year is not affected.
        final next = await service.buildDryRunPlan(closingYear: _year + 1);
        expect(next.alreadyPromoted, isFalse);
      });
    }
  });

  group('run', () {
    test('moves Forms 1 to 4 up, recording the old class and who', () async {
      final id = await run();
      for (final (studentId, from, to) in [
        ('s1', 'c1', 'c2'),
        ('s2', 'c2', 'c3'),
        ('s3', 'c3', 'c4'),
        ('s4', 'c4', 'c5'),
      ]) {
        final data = await student(studentId);
        expect(data['classId'], to, reason: studentId);
        expect(data['status'], 'active');
        expect(data['lastClassId'], from);
        expect(data['lastPromotionBatchId'], id);
        expect(data['updatedBy'], _admin);
        expect(data['updatedAt'], isA<Timestamp>());
      }
    });

    test('Form 5 become past students, keeping their class', () async {
      final id = await run();
      final data = await student('s5');
      expect(data['status'], 'past_student');
      expect(data['classId'], 'c5');
      expect(data['graduationYear'], _year);
      expect(data['archiveLabel'], 'Year 2026');
      expect(data['archivedAt'], isA<Timestamp>());
      expect(data['lastClassId'], 'c5');
      expect(data['lastPromotionBatchId'], id);
      expect(data['name'], 'Student s5');
    });

    test('leaves archived and earlier past students alone', () async {
      final before = await all('students');
      await run();
      expect(await student('left'), before['left']);
      expect(await student('past'), before['past']);
    });

    test('graduates leave the active counts of their old class', () async {
      await run();
      final counts = await FirestoreClassService(firestore: db)
          .watchActiveStudentCounts()
          .first;
      // c5 has only s4, moved up from Form 4; no Form 1 students are left.
      expect(counts, {'c2': 1, 'c3': 1, 'c4': 1, 'c5': 1});
    });

    test('saves the batch and a snapshot of each student moved', () async {
      final id = await run();
      final data = (await batch(id).get()).data()!;
      expect(data['status'], 'completed');
      expect(data['academicYear'], _year);
      expect(data['executedBy'], _admin);
      expect(data['completedAt'], isA<Timestamp>());
      expect(data['totalStudents'], 5);
      expect(data['formCounts'], {'1': 1, '2': 1, '3': 1, '4': 1, '5': 1});
      // Every class: the rules check students' new classes against it.
      expect((data['classCountsAfter'] as Map).keys, _classes.keys);

      final snapshots = await batch(id).collection('snapshots').get();
      expect(
        {for (final s in snapshots.docs) s.id: s['previousClassId']},
        {'s1': 'c1', 's2': 'c2', 's3': 'c3', 's4': 'c4', 's5': 'c5'},
      );
      expect(snapshots.docs.map((s) => s['previousStatus']).toSet(), {
        'active',
      });
    });

    test(
      'handles more students than fit in one write, and undoes them',
      () async {
        // 200 students a write when running, 400 when undoing.
        for (var i = 0; i < 450; i++) {
          await putStudent('many$i', i.isEven ? 'c4' : 'c5');
        }
        final before = await students();
        final id = await run();
        final after = await students();
        for (var i = 0; i < 450; i++) {
          expect(after['many$i']!['classId'], 'c5');
          expect(
            after['many$i']!['status'],
            i.isEven ? 'active' : 'past_student',
          );
        }
        expect(
          (await batch(id).collection('snapshots').get()).docs,
          hasLength(455),
        );
        await service.undoPromotion(id);
        expect(await students(), before);
      },
    );
  });

  group('undo', () {
    test('puts every student back as they were', () async {
      // As after an earlier promotion, whose fields must come back.
      await putStudent('s3', 'c3', 'active', {
        'lastClassId': 'c2',
        'lastPromotionBatchId': 'year-before',
      });
      final before = await students();
      final id = await run();
      expect(await students(), isNot(before));

      await service.undoPromotion(id);
      expect(await students(), before);
      final data = (await batch(id).get()).data()!;
      expect(data['status'], 'undone');
      expect(data['undoneBy'], _admin);
      expect(data['undoneAt'], isA<Timestamp>());
    });

    test('the year can then be run again', () async {
      await service.undoPromotion(await run());
      await run();
      expect((await student('s4'))['classId'], 'c5');
      expect((await student('s5'))['status'], 'past_student');
    });

    test('is refused unless the batch is completed', () async {
      final id = await run();
      final after = await all('students');
      for (final status in ['in_progress', 'undone']) {
        await batch(id).update({'status': status});
        await expectLater(service.undoPromotion(id), throwsStateError);
      }
      await expectLater(service.undoPromotion('missing'), throwsStateError);
      expect(await all('students'), after);
    });

    test('is refused once Form 1 has new students', () async {
      final id = await run();
      await putStudent('new', 'c1');
      final after = await all('students');
      await expectLater(
        service.undoPromotion(id),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('new Form 1 students'),
          ),
        ),
      );
      expect(await all('students'), after);
      expect((await batch(id).get())['status'], 'completed');
    });

    test('ignores archived students in Form 1', () async {
      final id = await run();
      await putStudent('new', 'c1', 'archived');
      await service.undoPromotion(id);
      expect((await student('s1'))['classId'], 'c1');
    });
  });

  // The steps under "Recovering a batch stuck at in_progress" in
  // docs/data-model.md.
  test('a run that stopped partway is recovered as documented', () async {
    final before = await students();
    // Only s4 and s5 were moved: put the others back, without snapshots.
    final id = await run();
    for (final other in ['s1', 's2', 's3']) {
      await db.collection('students').doc(other).set(before[other]!);
      await batch(id).collection('snapshots').doc(other).delete();
    }
    await batch(id)
        .update({'status': 'in_progress', 'completedAt': FieldValue.delete()});
    expect(
      (await service.buildDryRunPlan(closingYear: _year)).alreadyPromoted,
      isTrue,
    );

    await batch(id)
        .update({'status': 'completed', 'completedAt': Timestamp.now()});
    // s1 is still in Form 1, which looks like a new student.
    await expectLater(service.undoPromotion(id), throwsStateError);
    await putClass('c1', 'F1 Bijak');
    await service.undoPromotion(id);
    await putClass('c1', '1 Bijak');
    expect(await students(), before);

    await run();
    expect((await student('s1'))['classId'], 'c2');
    expect((await student('s4'))['classId'], 'c5');
    expect((await student('s5'))['status'], 'past_student');
  });
}
