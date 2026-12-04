import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/data/mock_attendance.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/day_submissions.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/services/admin_agenda_service.dart';
import 'package:sts_kehadiran/services/attendance_service.dart';
import 'package:sts_kehadiran/models/admin_agenda.dart';

import 'fakes/fake_attendance_service.dart';
import 'fakes/fake_class_service.dart';

final _day = DateTime(2026, 10, 21);
final _now = DateTime(2026, 10, 21, 9, 42);

AttendanceRegister _register(String classId, {DateTime? date}) =>
    AttendanceRegister(
      classId: classId,
      className: classId,
      date: date ?? _day,
      entries: const {'s1': AttendanceStatus.absent},
      submittedAt: DateTime(2026, 10, 21, 7, 28),
    );

void main() {
  group('Firestore updates', () {
    test('Done changes only status, processedAt and processedBy', () {
      expect(processedUpdate(adminUid: 'admin-1', at: 'SERVER_TIME'), {
        'status': 'processed',
        'processedAt': 'SERVER_TIME',
        'processedBy': 'admin-1',
      });
    });

    test('Undo returns to submitted and clears who and when', () {
      expect(unprocessedUpdate(), {
        'status': 'submitted',
        'processedAt': null,
        'processedBy': null,
      });
    });
  });

  group('in-memory attendance service', () {
    late FakeAttendanceService service;
    final id = AttendanceRegister.idFor('5-bijak', _day);

    setUp(() {
      service = FakeAttendanceService(
        registers: [
          _register('5-bijak'),
          _register('5-mesra'),
          _register('4-cerdik', date: DateTime(2026, 10, 20)),
        ],
        now: () => _now,
      );
    });

    test('lists only the chosen day', () async {
      final registers = await service.watchRegistersOn(_day).first;
      expect(
        registers.map((r) => r.classId),
        unorderedEquals(['5-bijak', '5-mesra']),
      );
      final earlier = await service
          .watchRegistersOn(DateTime(2026, 10, 20, 13))
          .first;
      expect(earlier.single.classId, '4-cerdik');
    });

    test('emits again when a new register arrives', () async {
      final emissions = service.watchRegistersOn(_day);
      final counts = emissions.map((r) => r.length).take(2).toList();
      await Future<void>.delayed(Duration.zero);
      service.put(_register('4-setia'));
      expect(await counts, [2, 3]);
    });

    test('Done marks the register processed, by whom and when', () async {
      final updates = service.watchRegister(id).take(2).toList();
      await Future<void>.delayed(Duration.zero);
      await service.markProcessed(id, adminUid: 'admin-1');

      final [before, after] = await updates;
      expect(before!.status, RegisterStatus.submitted);
      expect(after!.status, RegisterStatus.processed);
      expect(after.processedBy, 'admin-1');
      expect(after.processedAt, _now);
      expect(after.entries, before.entries);
      expect(service.processed, [(id, 'admin-1')]);
    });

    test('Undo returns the register to submitted', () async {
      await service.markProcessed(id, adminUid: 'admin-1');
      await service.markUnprocessed(id);
      final register = service[id]!;
      expect(register.status, RegisterStatus.submitted);
      expect(register.processedAt, isNull);
      expect(register.processedBy, isNull);
      expect(service.unprocessed, [id]);
    });

    test('processing a missing register fails, as in Firestore', () {
      expect(
        () => service.markProcessed('nope', adminUid: 'admin-1'),
        throwsStateError,
      );
    });

    test('a missing register is emitted as null', () async {
      expect(await service.watchRegister('nope').first, isNull);
    });
  });

  group('in-memory class service', () {
    test('lists classes and a class\'s students by name', () async {
      final service = FakeClassService(
        classes: const [
          SchoolClass(id: 'b', name: '5 Bijak'),
          SchoolClass(id: 'a', name: '4 Cerdik'),
        ],
        students: const [
          Student(id: 's2', name: 'Tan Mei Ling', classId: 'b'),
          Student(id: 's1', name: 'Alvin Jong', classId: 'b'),
          Student(id: 's3', name: 'Ivy Tiong', classId: 'a'),
        ],
      );
      expect((await service.watchClasses().first).map((c) => c.name), [
        '4 Cerdik',
        '5 Bijak',
      ]);
      expect((await service.watchStudents('b').first).map((s) => s.name), [
        'Alvin Jong',
        'Tan Mei Ling',
      ]);
    });
  });

  group('in-app sample', () {
    test('today agrees with the home screen\'s sample agenda', () async {
      final now = DateTime(2026, 10, 21, 10);
      final registers = await MockAttendanceService(now: () => now)
          .watchRegistersOn(now)
          .first;
      final classes = await MockClassService().watchClasses().first;
      final day = DaySubmissions.from(registers, classes);

      int agenda(AgendaItemKind kind) => MockAdminAgendaService.sample.items
          .firstWhere((item) => item.kind == kind)
          .count;
      expect(day.awaitingProcessing, agenda(AgendaItemKind.awaitingProcessing));
      expect(day.notSubmitted.length, agenda(AgendaItemKind.notSubmitted));
    });

    test('every register entry is a student of that class', () async {
      final now = DateTime(2026, 10, 21, 10);
      final service = MockAttendanceService(now: () => now);
      final classes = MockClassService();
      for (final day in [now, DateTime(2026, 10, 20)]) {
        for (final register in await service.watchRegistersOn(day).first) {
          final roll = await classes.watchStudents(register.classId).first;
          expect(register.entries.keys.toSet(), {
            for (final s in roll) s.id,
          }, reason: register.id);
          expect(register.count(AttendanceStatus.absent), 2);
          expect(register.count(AttendanceStatus.late), 1);
        }
      }
    });
  });
}
