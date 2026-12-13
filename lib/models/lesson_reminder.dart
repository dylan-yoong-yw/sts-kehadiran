import 'lesson.dart';

/// A weekly reminder one minute before a lesson in the teacher's timetable
/// (FR-07). Worked out on the phone from the lessons alone, so reminders
/// never need the network or the AI (CI-03, BR-09).
class LessonReminder {
  const LessonReminder({
    required this.id,
    required this.weekday,
    required this.hour,
    required this.minute,
    required this.title,
    required this.body,
  });

  /// How long before a lesson starts its reminder goes off (SRS FR-07).
  static const offset = Duration(minutes: 1);

  /// Notification ID; unique among the reminders of one timetable.
  final int id;

  /// The day the reminder goes off, as a [DateTime.weekday].
  final int weekday;
  final int hour;
  final int minute;

  /// e.g. "Physics – 5 Bijak".
  final String title;

  /// e.g. "Starts at 9:30".
  final String body;

  static const _minutesPerDay = 24 * 60;
  static const _minutesPerWeek = 7 * _minutesPerDay;

  /// One reminder per lesson in [lessons], [offset] before it starts, in
  /// week order (Monday first). IDs start at 1 in that order.
  static List<LessonReminder> forLessons(Iterable<Lesson> lessons) {
    final sorted = lessons.toList()
      ..sort((a, b) {
        final byDay = a.weekday.compareTo(b.weekday);
        return byDay != 0 ? byDay : a.startMinutes.compareTo(b.startMinutes);
      });
    return [
      for (final (index, lesson) in sorted.indexed)
        _forLesson(lesson, id: index + 1),
    ];
  }

  static LessonReminder _forLesson(Lesson lesson, {required int id}) {
    // Minutes since Monday 00:00. A lesson at midnight on Monday is
    // reminded at 23:59 on Sunday, so wrap round the week.
    final at =
        ((lesson.weekday - 1) * _minutesPerDay +
            lesson.startMinutes -
            offset.inMinutes) %
        _minutesPerWeek;
    return LessonReminder(
      id: id,
      weekday: at ~/ _minutesPerDay + 1,
      hour: at % _minutesPerDay ~/ 60,
      minute: at % 60,
      title: '${lesson.subject} – ${lesson.className}',
      body: 'Starts at ${Lesson.formatTime(lesson.start)}',
    );
  }

  /// The first time after [now] that this reminder goes off. Only the
  /// fields of [now] are used, so pass it in the school's time zone.
  DateTime nextAfter(DateTime now) {
    final daysAhead = (weekday - now.weekday) % 7;
    final candidate = DateTime(
      now.year,
      now.month,
      now.day + daysAhead,
      hour,
      minute,
    );
    return candidate.isAfter(now)
        ? candidate
        : DateTime(
            candidate.year,
            candidate.month,
            candidate.day + 7,
            hour,
            minute,
          );
  }

  @override
  bool operator ==(Object other) =>
      other is LessonReminder &&
      other.id == id &&
      other.weekday == weekday &&
      other.hour == hour &&
      other.minute == minute &&
      other.title == title &&
      other.body == body;

  @override
  int get hashCode => Object.hash(id, weekday, hour, minute, title, body);

  @override
  String toString() =>
      'LessonReminder($id, day $weekday '
      '$hour:${minute.toString().padLeft(2, '0')}, $title)';
}
