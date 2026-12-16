import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/lesson.dart';
import 'package:sts_kehadiran/models/lesson_reminder.dart';

Lesson _lesson(
  int weekday,
  int hour,
  int minute, {
  String subject = 'Physics',
  String className = '5 Bijak',
}) => Lesson(
  weekday: weekday,
  subject: subject,
  className: className,
  start: TimeOfDay(hour: hour, minute: minute),
  end: TimeOfDay(hour: hour + 1, minute: minute),
);

void main() {
  group('LessonReminder.forLessons (FR-07)', () {
    test('reminds one minute before the lesson, with subject, class and '
        'start time', () {
      final reminders = LessonReminder.forLessons([
        _lesson(DateTime.tuesday, 9, 30),
      ]);

      expect(reminders, const [
        LessonReminder(
          id: 1,
          weekday: DateTime.tuesday,
          hour: 9,
          minute: 29,
          title: 'Physics – 5 Bijak',
          body: 'Starts at 9:30',
        ),
      ]);
    });

    test('goes back an hour when the lesson starts on the hour', () {
      final reminder = LessonReminder.forLessons([
        _lesson(DateTime.monday, 8, 0),
      ]).single;

      expect((reminder.hour, reminder.minute), (7, 59));
    });

    test('goes back a day for a lesson at midnight', () {
      final monday = LessonReminder.forLessons([_lesson(DateTime.monday, 0, 0)])
          .single;
      final wednesday = LessonReminder.forLessons([
        _lesson(DateTime.wednesday, 0, 0),
      ]).single;

      expect(
        (monday.weekday, monday.hour, monday.minute),
        (DateTime.sunday, 23, 59),
      );
      expect(wednesday.weekday, DateTime.tuesday);
    });

    test('numbers reminders in week order, whatever the lesson order', () {
      final reminders = LessonReminder.forLessons([
        _lesson(DateTime.wednesday, 8, 0, subject: 'Biology'),
        _lesson(DateTime.monday, 11, 30, subject: 'Add. Maths'),
        _lesson(DateTime.monday, 8, 0, subject: 'Mathematics'),
      ]);

      expect(
        [for (final r in reminders) (r.id, r.title.split(' – ').first)],
        [(1, 'Mathematics'), (2, 'Add. Maths'), (3, 'Biology')],
      );
    });

    test('gives no reminders for an empty timetable', () {
      expect(LessonReminder.forLessons(const []), isEmpty);
    });
  });

  group('LessonReminder.nextAfter', () {
    const tuesday929 = LessonReminder(
      id: 1,
      weekday: DateTime.tuesday,
      hour: 9,
      minute: 29,
      title: 'Physics – 5 Bijak',
      body: 'Starts at 9:30',
    );

    test('is later the same day when the time has not come yet', () {
      // Tuesday 8 December 2026, 9:20.
      expect(
        tuesday929.nextAfter(DateTime(2026, 12, 8, 9, 20)),
        DateTime(2026, 12, 8, 9, 29),
      );
    });

    test('is next week once the time has passed, or is now', () {
      expect(
        tuesday929.nextAfter(DateTime(2026, 12, 8, 10)),
        DateTime(2026, 12, 15, 9, 29),
      );
      expect(
        tuesday929.nextAfter(DateTime(2026, 12, 8, 9, 29)),
        DateTime(2026, 12, 15, 9, 29),
      );
    });

    test('moves on to the right weekday, across a month end', () {
      // Wednesday 30 December 2026 -> Tuesday 5 January 2027.
      expect(
        tuesday929.nextAfter(DateTime(2026, 12, 30, 7)),
        DateTime(2027, 1, 5, 9, 29),
      );
    });
  });
}
