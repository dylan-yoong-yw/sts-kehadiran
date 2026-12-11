import 'dart:async';

import '../models/lesson.dart';
import '../models/lesson_reminder.dart';
import 'timetable_service.dart';

/// Shows class reminders on the phone (FR-07). Screens and [ReminderSync]
/// depend on this interface so tests can stand in for the notifications
/// plugin; the app uses `LocalReminderService`.
abstract class ReminderService {
  /// Asks the user to allow reminders if they have not decided yet (A8).
  /// Returns whether reminders can be shown.
  Future<bool> requestPermission();

  /// Whether reminders can be shown now, without asking.
  Future<bool> areEnabled();

  /// Replaces every scheduled reminder with [reminders], each repeating
  /// every week until replaced or cancelled.
  Future<void> scheduleWeekly(List<LessonReminder> reminders);

  /// Removes every scheduled reminder, e.g. on sign-out.
  Future<void> cancelAll();
}

/// [ReminderService] that only remembers what it was asked to schedule,
/// for tests and for running without a phone's notifications.
class InMemoryReminderService implements ReminderService {
  InMemoryReminderService({this.allowed = true});

  /// Whether the user allows reminders.
  bool allowed;

  /// How often [requestPermission] was called.
  int permissionRequests = 0;

  /// The reminders scheduled now.
  List<LessonReminder> scheduled = const [];

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return allowed;
  }

  @override
  Future<bool> areEnabled() async => allowed;

  @override
  Future<void> scheduleWeekly(List<LessonReminder> reminders) async =>
      scheduled = List.unmodifiable(reminders);

  @override
  Future<void> cancelAll() async => scheduled = const [];
}

/// Keeps a teacher's reminders in step with their timetable (FR-06,
/// FR-07): every time the timetable changes, all reminders are replaced,
/// so an edited or deleted lesson never leaves an outdated reminder.
class ReminderSync {
  ReminderSync({required this.timetable, required this.reminders});

  final TimetableService timetable;
  final ReminderService reminders;

  StreamSubscription<List<Lesson>>? _subscription;

  /// Scheduling calls run one after another, so a quick second change
  /// cannot be overtaken by a slower first one.
  Future<void> _queue = Future.value();

  /// Starts following [teacherId]'s timetable; stops following any other.
  void start(String teacherId) {
    unawaited(_subscription?.cancel());
    _subscription = timetable
        .watchLessons(teacherId)
        .listen(
          (lessons) => _run(
            () => reminders.scheduleWeekly(LessonReminder.forLessons(lessons)),
          ),
        );
  }

  /// Stops following the timetable and removes every reminder, so the next
  /// person to sign in on this phone gets none of them.
  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
    await _run(reminders.cancelAll);
  }

  /// Resolves once every scheduling call made so far has finished.
  Future<void> get idle => _queue;

  Future<void> _run(Future<void> Function() action) =>
      _queue = _queue.then((_) => action()).catchError((Object _) {
        // A failed call (e.g. the plugin refusing) must not block later
        // ones; the next timetable change schedules everything again.
      });
}
