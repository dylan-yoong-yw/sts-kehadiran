import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/attendance_alert.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/services/my_classes_service.dart';
import 'package:sts_kehadiran/services/register_service.dart';
import 'package:sts_kehadiran/services/reminder_service.dart';

const _bijak = SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 't1');
const _cemerlang = SchoolClass(
  id: '4-cemerlang',
  name: '4 Cemerlang',
  teacherId: 't1',
);

/// Tuesday 8 December 2026, 6:50 AM: before the 7:25 warning.
final _tuesdayEarly = DateTime(2026, 12, 8, 6, 50);

/// The teacher's classes, changeable by the test.
class _Classes implements MyClassesService {
  final controller = StreamController<List<SchoolClass>>.broadcast();

  @override
  Stream<List<SchoolClass>> watchMyClasses() => controller.stream;
}

/// Today's registers, one stream per class, fed by the test.
class _Registers implements RegisterService {
  final controllers = <String, StreamController<AttendanceRegister?>>{};

  StreamController<AttendanceRegister?> of(String classId) =>
      controllers.putIfAbsent(classId, StreamController.broadcast);

  @override
  Stream<AttendanceRegister?> watchRegister(String classId, DateTime date) =>
      of(classId).stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AttendanceRegister _submitted(SchoolClass schoolClass) => AttendanceRegister(
  classId: schoolClass.id,
  className: schoolClass.name,
  date: DateTime(2026, 12, 8),
  entries: const {'s1': AttendanceStatus.present},
);

void main() {
  group('AttendanceAlert.plan (FR-07)', () {
    test('warns at 7:25 on school days, naming unsubmitted classes', () {
      final alerts = AttendanceAlert.plan(
        now: _tuesdayEarly,
        classes: const [_bijak],
        submittedToday: const {},
      );

      // Tue 8 to Mon 14 December: five school days, no weekend.
      expect(
        [for (final a in alerts) a.at],
        [
          DateTime(2026, 12, 8, 7, 25),
          DateTime(2026, 12, 9, 7, 25),
          DateTime(2026, 12, 10, 7, 25),
          DateTime(2026, 12, 11, 7, 25),
          DateTime(2026, 12, 14, 7, 25),
        ],
      );
      expect(
        alerts.first.body,
        'Attendance for 5 Bijak isn’t submitted yet. Submit it before '
        '7:30 AM.',
      );
      expect(alerts.every((a) => a.id >= AttendanceAlert.firstId), isTrue);
    });

    test('leaves out today once every class is submitted', () {
      final alerts = AttendanceAlert.plan(
        now: _tuesdayEarly,
        classes: const [_bijak, _cemerlang],
        submittedToday: const {'5-bijak', '4-cemerlang'},
      );

      expect(alerts.first.at, DateTime(2026, 12, 9, 7, 25));
    });

    test('names only the classes still to submit today', () {
      final alerts = AttendanceAlert.plan(
        now: _tuesdayEarly,
        classes: const [_bijak, _cemerlang],
        submittedToday: const {'5-bijak'},
      );

      expect(alerts.first.body, startsWith('Attendance for 4 Cemerlang isn’t'));
      expect(
        alerts[1].body,
        startsWith('Attendance for 5 Bijak and 4 Cemerlang isn’t'),
      );
    });

    test('has no warning for today after 7:25', () {
      final alerts = AttendanceAlert.plan(
        now: DateTime(2026, 12, 8, 7, 25),
        classes: const [_bijak],
        submittedToday: const {},
      );

      expect(alerts.first.at, DateTime(2026, 12, 9, 7, 25));
    });

    test('gives a teacher with no classes no warnings', () {
      expect(
        AttendanceAlert.plan(
          now: _tuesdayEarly,
          classes: const [],
          submittedToday: const {},
        ),
        isEmpty,
      );
    });
  });

  group('AttendanceAlertSync (FR-07)', () {
    late _Classes classes;
    late _Registers registers;
    late InMemoryReminderService reminders;
    late AttendanceAlertSync sync;

    setUp(() {
      classes = _Classes();
      registers = _Registers();
      reminders = InMemoryReminderService();
      sync = AttendanceAlertSync(
        classes: classes,
        registers: registers,
        reminders: reminders,
        now: () => _tuesdayEarly,
      );
    });

    Future<void> settle() async {
      await pumpEventQueue();
      await sync.idle;
    }

    bool warnsToday() =>
        reminders.alerts.any((a) => a.at == DateTime(2026, 12, 8, 7, 25));

    test('warns today until the register is submitted', () async {
      sync.start();
      classes.controller.add(const [_bijak]);
      await settle();
      expect(warnsToday(), isTrue);

      registers.of(_bijak.id).add(_submitted(_bijak));
      await settle();
      expect(warnsToday(), isFalse);
      expect(reminders.alerts, isNotEmpty);
    });

    test('warns again for a class assigned later', () async {
      sync.start();
      classes.controller.add(const [_bijak]);
      await settle();
      registers.of(_bijak.id).add(_submitted(_bijak));
      await settle();
      expect(warnsToday(), isFalse);

      classes.controller.add(const [_bijak, _cemerlang]);
      await settle();

      expect(warnsToday(), isTrue);
      expect(
        reminders.alerts.first.body,
        startsWith('Attendance for 4 Cemerlang'),
      );
    });

    test('removes the warnings on stop', () async {
      sync.start();
      classes.controller.add(const [_bijak]);
      await settle();

      await sync.stop();

      expect(reminders.alerts, isEmpty);
    });

    test('leaves lesson reminders alone', () async {
      await reminders.scheduleWeekly(const []);
      sync.start();
      classes.controller.add(const [_bijak]);
      await settle();

      expect(reminders.scheduled, isEmpty);
      expect(reminders.alerts, isNotEmpty);
    });
  });
}
