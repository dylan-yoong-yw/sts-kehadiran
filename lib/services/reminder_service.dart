import 'dart:async';

import '../models/attendance_alert.dart';
import '../models/attendance_register.dart';
import '../models/lesson.dart';
import '../models/lesson_reminder.dart';
import '../models/school_class.dart';
import 'my_classes_service.dart';
import 'register_service.dart';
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

  /// Replaces every scheduled lesson reminder with [reminders], each
  /// repeating every week until replaced or cancelled. Attendance warnings
  /// are left as they are.
  Future<void> scheduleWeekly(List<LessonReminder> reminders);

  /// Replaces every scheduled attendance warning with [alerts], each going
  /// off once. Lesson reminders are left as they are.
  Future<void> scheduleAlerts(List<AttendanceAlert> alerts);

  /// Removes every scheduled reminder and warning, e.g. on sign-out.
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

  /// The lesson reminders scheduled now.
  List<LessonReminder> scheduled = const [];

  /// The attendance warnings scheduled now.
  List<AttendanceAlert> alerts = const [];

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
  Future<void> scheduleAlerts(List<AttendanceAlert> alerts) async =>
      this.alerts = List.unmodifiable(alerts);

  @override
  Future<void> cancelAll() async {
    scheduled = const [];
    alerts = const [];
  }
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
    // Not awaited: cancelling a timetable stream can wait for its next
    // event, and the reminders must go now (e.g. when turned off in
    // Profile → Class Reminders).
    unawaited(_subscription?.cancel());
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

/// Keeps the warnings for unsubmitted morning attendance in step with the
/// teacher's classes and today's registers (FR-03, FR-07): today's warning
/// is removed as soon as every class's register is submitted, including
/// one queued offline, and comes back if a class is added.
class AttendanceAlertSync {
  AttendanceAlertSync({
    required this.classes,
    required this.registers,
    required this.reminders,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final MyClassesService classes;
  final RegisterService registers;
  final ReminderService reminders;
  final DateTime Function() _now;

  StreamSubscription<List<SchoolClass>>? _classesSubscription;
  final _registerSubscriptions =
      <String, StreamSubscription<AttendanceRegister?>>{};
  List<SchoolClass> _classes = const [];
  final _submittedToday = <String>{};

  /// Planning calls run one after another, like [ReminderSync]'s.
  Future<void> _queue = Future.value();

  /// Starts following the signed-in teacher's classes and today's
  /// registers.
  void start() {
    _cancelSubscriptions();
    final today = _now();
    _classesSubscription = classes.watchMyClasses().listen((mine) {
      _classes = mine;
      final ids = {for (final schoolClass in mine) schoolClass.id};
      for (final id in _registerSubscriptions.keys.toList()) {
        if (!ids.contains(id)) {
          unawaited(_registerSubscriptions.remove(id)?.cancel());
          _submittedToday.remove(id);
        }
      }
      for (final schoolClass in mine) {
        _registerSubscriptions.putIfAbsent(
          schoolClass.id,
          () => registers.watchRegister(schoolClass.id, today).listen(
            (register) {
              if (register == null) {
                _submittedToday.remove(schoolClass.id);
              } else {
                _submittedToday.add(schoolClass.id);
              }
              _plan();
            },
            // Unknown counts as not submitted: better a needless
            // warning than a missed one.
            onError: (Object _) {},
          ),
        );
      }
      _plan();
    }, onError: (Object _) {});
  }

  /// Stops following and removes the warnings.
  Future<void> stop() async {
    _cancelSubscriptions();
    await _run(() => reminders.scheduleAlerts(const []));
  }

  /// Resolves once every planning call made so far has finished.
  Future<void> get idle => _queue;

  void _plan() => unawaited(
    _run(
      () => reminders.scheduleAlerts(
        AttendanceAlert.plan(
          now: _now(),
          classes: _classes,
          submittedToday: {..._submittedToday},
        ),
      ),
    ),
  );

  void _cancelSubscriptions() {
    unawaited(_classesSubscription?.cancel());
    _classesSubscription = null;
    for (final subscription in _registerSubscriptions.values) {
      unawaited(subscription.cancel());
    }
    _registerSubscriptions.clear();
    _submittedToday.clear();
  }

  Future<void> _run(Future<void> Function() action) =>
      _queue = _queue.then((_) => action()).catchError((Object _) {
        // As in ReminderSync: a failure must not block later calls.
      });
}
