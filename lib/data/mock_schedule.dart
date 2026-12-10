import 'package:flutter/material.dart' show TimeOfDay;

import '../models/class_attendance.dart';
import '../models/lesson.dart';
import '../services/timetable_service.dart';

/// Sample data shown until classes and timetables come from Firestore.
abstract final class MockSchedule {
  /// Monday's sample lessons, the first part of [week].
  static const lessons = [
    Lesson(
      subject: 'Mathematics',
      className: '4 Cemerlang',
      start: TimeOfDay(hour: 8, minute: 0),
      end: TimeOfDay(hour: 9, minute: 0),
    ),
    Lesson(
      subject: 'Physics',
      className: '5 Bijak',
      start: TimeOfDay(hour: 9, minute: 30),
      end: TimeOfDay(hour: 10, minute: 30),
    ),
    Lesson(
      subject: 'Add. Maths',
      className: '3 Bestari',
      start: TimeOfDay(hour: 11, minute: 30),
      end: TimeOfDay(hour: 12, minute: 30),
    ),
  ];

  /// A sample teaching week, Monday to Friday, for the Timetable tab.
  static const week = [
    ...lessons,
    Lesson(
      weekday: DateTime.tuesday,
      subject: 'Mathematics',
      className: '4 Bijak',
      start: TimeOfDay(hour: 8, minute: 0),
      end: TimeOfDay(hour: 9, minute: 0),
    ),
    Lesson(
      weekday: DateTime.tuesday,
      subject: 'Mathematics',
      className: '3 Mesra',
      start: TimeOfDay(hour: 9, minute: 0),
      end: TimeOfDay(hour: 10, minute: 0),
    ),
    Lesson(
      weekday: DateTime.tuesday,
      subject: 'Add. Maths',
      className: '4 Bijak',
      start: TimeOfDay(hour: 11, minute: 0),
      end: TimeOfDay(hour: 12, minute: 0),
    ),
    Lesson(
      weekday: DateTime.wednesday,
      subject: 'Physics',
      className: '5 Bijak',
      start: TimeOfDay(hour: 7, minute: 30),
      end: TimeOfDay(hour: 8, minute: 30),
    ),
    Lesson(
      weekday: DateTime.wednesday,
      subject: 'Mathematics',
      className: '4 Cemerlang',
      start: TimeOfDay(hour: 10, minute: 0),
      end: TimeOfDay(hour: 11, minute: 0),
    ),
    Lesson(
      weekday: DateTime.thursday,
      subject: 'Add. Maths',
      className: '3 Bestari',
      start: TimeOfDay(hour: 8, minute: 0),
      end: TimeOfDay(hour: 9, minute: 30),
    ),
    Lesson(
      weekday: DateTime.thursday,
      subject: 'Physics',
      className: '5 Bijak',
      start: TimeOfDay(hour: 11, minute: 0),
      end: TimeOfDay(hour: 12, minute: 0),
    ),
    Lesson(
      weekday: DateTime.thursday,
      subject: 'Mathematics',
      className: '4 Bijak',
      start: TimeOfDay(hour: 12, minute: 0),
      end: TimeOfDay(hour: 13, minute: 0),
    ),
    Lesson(
      weekday: DateTime.friday,
      subject: 'Mathematics',
      className: '3 Mesra',
      start: TimeOfDay(hour: 8, minute: 0),
      end: TimeOfDay(hour: 9, minute: 0),
    ),
    Lesson(
      weekday: DateTime.friday,
      subject: 'Add. Maths',
      className: '4 Bijak',
      start: TimeOfDay(hour: 9, minute: 0),
      end: TimeOfDay(hour: 10, minute: 0),
    ),
  ];

  static const classes = [
    ClassAttendance(
      className: '3 Bestari',
      status: ClassSubmissionStatus.notTaken,
    ),
    ClassAttendance(
      className: '4 Cemerlang',
      status: ClassSubmissionStatus.submitted,
    ),
  ];

  /// Attendance reports are due to the school admin by this time (FR-03).
  static const reportDeadline = TimeOfDay(hour: 7, minute: 30);
}

/// [TimetableService] with [MockSchedule.week] for every teacher. Changes
/// last while the app runs.
class MockTimetableService extends InMemoryTimetableService {
  MockTimetableService() : super(sampleWeek: MockSchedule.week);
}
