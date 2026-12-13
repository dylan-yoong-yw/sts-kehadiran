import 'school_class.dart';

/// A one-off warning that morning attendance has not been submitted
/// (FR-07: "pending attendance warnings"), at [time] on a school day.
class AttendanceAlert {
  const AttendanceAlert({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
  });

  /// When the warning goes off: five minutes before the 7:30 AM deadline
  /// for submitting attendance to the office (SRS A5).
  static const time = (hour: 7, minute: 25);

  /// Notification IDs from here up are attendance warnings; lesson
  /// reminders use the IDs below, so each kind can be replaced on its own.
  static const firstId = 1000;

  /// How many days ahead warnings are planned. They are planned again every
  /// time the app runs, so a teacher who opens it weekly keeps them.
  static const daysAhead = 7;

  final int id;

  /// When it goes off, in the school's time zone.
  final DateTime at;
  final String title;
  final String body;

  /// Warnings for the school days (Monday to Friday) of the next
  /// [daysAhead] days whose [time] is after [now].
  ///
  /// Today's warning names only the [classes] whose IDs are not in
  /// [submittedToday], and there is none once all are submitted; later days
  /// name every class, as nothing can be submitted for them yet. A teacher
  /// with no classes gets none (BR-02).
  static List<AttendanceAlert> plan({
    required DateTime now,
    required List<SchoolClass> classes,
    required Set<String> submittedToday,
  }) {
    final alerts = <AttendanceAlert>[];
    for (var offset = 0; offset < daysAhead; offset++) {
      final at = DateTime(
        now.year,
        now.month,
        now.day + offset,
        time.hour,
        time.minute,
      );
      if (at.weekday > DateTime.friday || !at.isAfter(now)) continue;
      final pending = [
        for (final schoolClass in classes)
          if (offset > 0 || !submittedToday.contains(schoolClass.id))
            schoolClass.name,
      ];
      if (pending.isEmpty) continue;
      alerts.add(
        AttendanceAlert(
          id: firstId + offset,
          at: at,
          title: 'Morning attendance not submitted',
          body:
              'Attendance for ${_join(pending)} isn’t submitted yet. '
              'Submit it before 7:30 AM.',
        ),
      );
    }
    return alerts;
  }

  /// "5 Bijak", "5 Bijak and 4 Cemerlang", or "A, B and C".
  static String _join(List<String> names) => names.length == 1
      ? names.single
      : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';

  @override
  bool operator ==(Object other) =>
      other is AttendanceAlert &&
      other.id == id &&
      other.at == at &&
      other.title == title &&
      other.body == body;

  @override
  int get hashCode => Object.hash(id, at, title, body);

  @override
  String toString() => 'AttendanceAlert($id, $at, $body)';
}
