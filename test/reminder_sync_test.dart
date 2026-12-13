import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/lesson.dart';
import 'package:sts_kehadiran/services/reminder_service.dart';
import 'package:sts_kehadiran/services/timetable_service.dart';

const _teacher = 'teacher-1';

const _maths = Lesson(
  weekday: DateTime.monday,
  subject: 'Mathematics',
  className: '4 Cemerlang',
  start: TimeOfDay(hour: 8, minute: 0),
  end: TimeOfDay(hour: 9, minute: 0),
);

const _physics = Lesson(
  weekday: DateTime.tuesday,
  subject: 'Physics',
  className: '5 Bijak',
  start: TimeOfDay(hour: 9, minute: 30),
  end: TimeOfDay(hour: 10, minute: 30),
);

void main() {
  late InMemoryTimetableService timetable;
  late InMemoryReminderService reminders;
  late ReminderSync sync;

  Future<void> settle() async {
    await pumpEventQueue();
    await sync.idle;
  }

  List<String> scheduledTitles() => [
    for (final reminder in reminders.scheduled) reminder.title,
  ];

  setUp(() {
    timetable = InMemoryTimetableService(sampleWeek: const [_maths]);
    reminders = InMemoryReminderService();
    sync = ReminderSync(timetable: timetable, reminders: reminders);
  });

  group('ReminderSync (FR-07)', () {
    test('schedules a reminder for each lesson in the timetable', () async {
      sync.start(_teacher);
      await settle();

      expect(scheduledTitles(), ['Mathematics – 4 Cemerlang']);
    });

    test('adds a reminder when a lesson is added', () async {
      sync.start(_teacher);
      await settle();

      await timetable.addLesson(_teacher, _physics);
      await settle();

      expect(scheduledTitles(), [
        'Mathematics – 4 Cemerlang',
        'Physics – 5 Bijak',
      ]);
    });

    test('moves the reminder when a lesson is edited', () async {
      sync.start(_teacher);
      await settle();

      final maths = timetable.lessonsOf(_teacher).single;
      await timetable.updateLesson(
        _teacher,
        maths.copyWith(
          start: const TimeOfDay(hour: 10, minute: 0),
          end: const TimeOfDay(hour: 11, minute: 0),
        ),
      );
      await settle();

      final reminder = reminders.scheduled.single;
      expect((reminder.hour, reminder.minute), (9, 59));
    });

    test('removes the reminder when a lesson is deleted', () async {
      sync.start(_teacher);
      await settle();

      final maths = timetable.lessonsOf(_teacher).single;
      await timetable.deleteLesson(_teacher, maths.id);
      await settle();

      expect(reminders.scheduled, isEmpty);
    });

    test('removes every reminder and stops following on stop', () async {
      sync.start(_teacher);
      await settle();

      await sync.stop();
      await timetable.addLesson(_teacher, _physics);
      await settle();

      expect(reminders.scheduled, isEmpty);
    });

    test(
      'follows only the latest teacher after start is called again',
      () async {
        sync.start(_teacher);
        await settle();

        sync.start('teacher-2');
        await settle();
        await timetable.addLesson(_teacher, _physics);
        await settle();

        // teacher-2 starts with the sample week only; teacher-1's new lesson
        // must not appear.
        expect(scheduledTitles(), ['Mathematics – 4 Cemerlang']);
      },
    );
  });
}
