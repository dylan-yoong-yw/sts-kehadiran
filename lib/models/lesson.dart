import 'package:flutter/material.dart' show TimeOfDay;

import 'map_fields.dart';

/// One lesson in a teacher's weekly timetable, stored at
/// `users/{uid}/timetable/{lessonId}`. See docs/data-model.md.
class Lesson {
  const Lesson({
    this.id = '',
    this.weekday = DateTime.monday,
    required this.subject,
    required this.className,
    required this.start,
    required this.end,
  });

  /// The Firestore document ID; empty for a lesson not yet saved.
  final String id;

  /// The school day, as a [DateTime.weekday]: 1 (Monday) to 5 (Friday).
  final int weekday;
  final String subject;
  final String className;
  final TimeOfDay start;
  final TimeOfDay end;

  /// Minutes since midnight, for sorting and overlap checks.
  int get startMinutes => start.hour * 60 + start.minute;
  int get endMinutes => end.hour * 60 + end.minute;

  /// Whether this lesson and [other] are on the same day at the same time.
  bool overlaps(Lesson other) =>
      weekday == other.weekday &&
      startMinutes < other.endMinutes &&
      other.startMinutes < endMinutes;

  DateTime startOn(DateTime day) =>
      DateTime(day.year, day.month, day.day, start.hour, start.minute);

  DateTime endOn(DateTime day) =>
      DateTime(day.year, day.month, day.day, end.hour, end.minute);

  bool isInProgress(DateTime now) =>
      !now.isBefore(startOn(now)) && now.isBefore(endOn(now));

  /// e.g. "8:00–9:00".
  String get timeRange => '${formatTime(start)}–${formatTime(end)}';

  /// 24-hour time without a leading zero, e.g. "8:00" or "13:30".
  static String formatTime(TimeOfDay time) =>
      '${time.hour}:${time.minute.toString().padLeft(2, '0')}';

  /// Stored form of a time: "HH:mm", e.g. "08:00". Sorts as text.
  static String storedTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  static TimeOfDay? _parseTime(String? value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value ?? '');
    if (match == null) return null;
    final hour = int.parse(match[1]!);
    final minute = int.parse(match[2]!);
    if (hour > 23 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  /// Reads `users/{uid}/timetable/{id}`. Throws a [FormatException] when a
  /// field is missing or invalid, so the caller can skip the lesson.
  factory Lesson.fromMap(String id, Map<String, dynamic> data) {
    final subject = data.text('subject');
    final className = data.text('className');
    final weekday = data['weekday'];
    final start = _parseTime(data.text('start'));
    final end = _parseTime(data.text('end'));
    if (subject == null ||
        className == null ||
        weekday is! int ||
        weekday < DateTime.monday ||
        weekday > DateTime.friday ||
        start == null ||
        end == null) {
      throw FormatException('Lesson $id has missing or invalid fields.');
    }
    return Lesson(
      id: id,
      weekday: weekday,
      subject: subject,
      className: className,
      start: start,
      end: end,
    );
  }

  /// The fields written to Firestore (the ID is the document's).
  Map<String, Object?> toMap() => {
    'subject': subject,
    'className': className,
    'weekday': weekday,
    'start': storedTime(start),
    'end': storedTime(end),
  };

  Lesson copyWith({
    String? id,
    int? weekday,
    String? subject,
    String? className,
    TimeOfDay? start,
    TimeOfDay? end,
  }) => Lesson(
    id: id ?? this.id,
    weekday: weekday ?? this.weekday,
    subject: subject ?? this.subject,
    className: className ?? this.className,
    start: start ?? this.start,
    end: end ?? this.end,
  );

  @override
  bool operator ==(Object other) =>
      other is Lesson &&
      other.id == id &&
      other.weekday == weekday &&
      other.subject == subject &&
      other.className == className &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(id, weekday, subject, className, start, end);

  @override
  String toString() =>
      'Lesson($id, day $weekday, $subject, $className, $timeRange)';
}

/// [lessons] by start time.
List<Lesson> sortByStart(Iterable<Lesson> lessons) =>
    lessons.toList()..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

/// The lesson happening now, or else the next one today; null when today's
/// lessons are over.
Lesson? nextLesson(List<Lesson> lessons, DateTime now) {
  final remaining = lessons.where((l) => now.isBefore(l.endOn(now))).toList()
    ..sort((a, b) => a.startOn(now).compareTo(b.startOn(now)));
  return remaining.isEmpty ? null : remaining.first;
}
