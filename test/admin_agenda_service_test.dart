import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/data/mock_attendance.dart';
import 'package:sts_kehadiran/models/admin_agenda.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/services/admin_agenda_service.dart';

import 'fakes/fake_attendance_service.dart';
import 'fakes/fake_class_service.dart';
import 'helpers/admin_test_app.dart';

/// Each agenda's counts, as (awaiting processing, not submitted).
(int, int) _counts(AdminAgenda agenda) {
  int count(AgendaItemKind kind) =>
      agenda.items.firstWhere((item) => item.kind == kind).count;
  return (
    count(AgendaItemKind.awaitingProcessing),
    count(AgendaItemKind.notSubmitted),
  );
}

/// Collects every agenda [service] emits.
List<(int, int)> _record(LiveAdminAgendaService service) {
  final seen = <(int, int)>[];
  service.watchToday().listen((agenda) => seen.add(_counts(agenda)));
  return seen;
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeAttendanceService attendance;
  late FakeClassService classes;
  late LiveAdminAgendaService service;

  setUp(() {
    // 5 Bijak submitted today; 5 Mesra, 5 Jujur and 5 Setia have not.
    attendance = fakeAttendance([
      bijakRegister,
      // Yesterday's register is not counted.
      testRegister('5-mesra', date: DateTime(2026, 10, 20)),
    ]);
    classes = fakeClasses();
    service = LiveAdminAgendaService(
      attendance: attendance,
      classes: classes,
      now: () => testNow,
    );
  });

  test('counts today\'s registers and the assigned classes missing', () async {
    expect(_counts(await service.watchToday().first), (1, 3));
    expect(attendance.requestedDays, ['2026-10-21']);
  });

  test('a new register lowers "not yet submitted"', () async {
    final seen = _record(service);
    await _flush();
    attendance.put(testRegister('5-mesra'));
    await _flush();
    expect(seen, [(1, 3), (2, 2)]);
  });

  test('Done lowers "awaiting processing", and Undo raises it', () async {
    final seen = _record(service);
    await _flush();
    await attendance.markProcessed(bijakRegister.id, adminUid: testAdminUid);
    await _flush();
    await attendance.markUnprocessed(bijakRegister.id);
    await _flush();
    expect(seen, [(1, 3), (0, 3), (1, 3)]);
  });

  test('a class given a teacher is then expected to submit', () async {
    final seen = _record(service);
    await _flush();
    classes.putClass(
      const SchoolClass(id: '1-amanah', name: '1 Amanah', teacherId: 't9'),
    );
    await _flush();
    expect(seen, [(1, 3), (1, 4)]);
  });

  test('waits for both registers and classes before counting', () async {
    classes.loading = true;
    final seen = _record(service);
    await _flush();
    expect(seen, isEmpty);
  });

  test('passes on an error from either source', () async {
    for (final fail in [
      () => attendance.watchError = 'offline',
      () => classes.watchError = 'offline',
    ]) {
      attendance.watchError = null;
      classes.watchError = null;
      fail();
      await expectLater(service.watchToday(), emitsError('offline'));
    }
  });

  test('the in-app sample matches the home design: 3 and 2', () async {
    final now = DateTime(2026, 10, 21, 10);
    final sample = LiveAdminAgendaService(
      attendance: MockAttendanceService(now: () => now),
      classes: MockClassService(),
      now: () => now,
    );
    expect(_counts(await sample.watchToday().first), (3, 2));
  });
}
