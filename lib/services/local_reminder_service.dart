import 'dart:typed_data';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/attendance_alert.dart';
import '../models/lesson_reminder.dart';
import 'reminder_service.dart';

/// [ReminderService] over the phone's own notifications
/// (flutter_local_notifications). Reminders are scheduled on the phone, so
/// they go off without internet and even when the app is closed (CI-03).
class LocalReminderService implements ReminderService {
  LocalReminderService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// The school is in Sarawak, so lesson times are Malaysian time whatever
  /// time zone the phone is set to.
  static const schoolTimeZone = 'Asia/Kuala_Lumpur';

  static const _channelId = 'class_reminders';

  /// Android's FLAG_INSISTENT: the vibration repeats until the teacher
  /// opens or dismisses the reminder (SRS FR-07: repeated vibration).
  static const _flagInsistent = 4;

  /// Stop vibrating after two minutes, once the lesson has started, in case
  /// the phone is in a bag.
  static const _stopAfter = Duration(minutes: 2);

  final FlutterLocalNotificationsPlugin _plugin;

  late final Future<void> _ready = _initialise();

  Future<void> _initialise() async {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(schoolTimeZone));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Permission is asked for in requestPermission, not at start-up.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  /// Vibration only, no sound, so a reminder does not disturb the lesson
  /// in progress. Android fixes these when the channel is first created.
  static final _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Class reminders',
      channelDescription:
          'Vibrates one minute before each lesson in your '
          'timetable.',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      playSound: false,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 700, 300, 700]),
      additionalFlags: Int32List.fromList([_flagInsistent]),
      timeoutAfter: _stopAfter.inMilliseconds,
    ),
    iOS: const DarwinNotificationDetails(presentSound: false),
  );

  @override
  Future<bool> requestPermission() async {
    await _ready;
    final android = _android;
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    return await _ios?.requestPermissions(alert: true) ?? false;
  }

  @override
  Future<bool> areEnabled() async {
    await _ready;
    final android = _android;
    if (android != null) {
      return await android.areNotificationsEnabled() ?? false;
    }
    final permissions = await _ios?.checkPermissions();
    return permissions?.isEnabled ?? false;
  }

  @override
  Future<void> scheduleWeekly(List<LessonReminder> reminders) =>
      _serial(() async {
        await _cancelWhere((id) => id < AttendanceAlert.firstId);
        final mode = await _scheduleMode();
        final now = tz.TZDateTime.now(tz.local);
        for (final reminder in reminders) {
          await _plugin.zonedSchedule(
            id: reminder.id,
            title: reminder.title,
            body: reminder.body,
            scheduledDate: _inSchoolTime(reminder.nextAfter(now)),
            notificationDetails: _details,
            androidScheduleMode: mode,
            // Repeat on the same weekday and time every week.
            matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
          );
        }
      });

  @override
  Future<void> scheduleAlerts(List<AttendanceAlert> alerts) =>
      _serial(() async {
        await _cancelWhere((id) => id >= AttendanceAlert.firstId);
        final mode = await _scheduleMode();
        for (final alert in alerts) {
          // Goes off once; the plan is made again every time the app runs.
          await _plugin.zonedSchedule(
            id: alert.id,
            title: alert.title,
            body: alert.body,
            scheduledDate: _inSchoolTime(alert.at),
            notificationDetails: _details,
            androidScheduleMode: mode,
          );
        }
      });

  /// Plugin calls run one after another, so lesson reminders and
  /// attendance warnings never cancel each other mid-way.
  Future<void> _queue = Future.value();

  Future<void> _serial(Future<void> Function() action) {
    final next = _queue.then((_) async {
      await _ready;
      await action();
    });
    _queue = next.catchError((Object _) {});
    return next;
  }

  Future<void> _cancelWhere(bool Function(int id) test) async {
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if (test(pending.id)) await _plugin.cancel(id: pending.id);
    }
  }

  /// Exact alarms keep reminders within the minute (SRS O3). Without them
  /// Android may deliver a few minutes late, which beats no reminder.
  Future<AndroidScheduleMode> _scheduleMode() async =>
      (await _android?.canScheduleExactNotifications() ?? true)
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  /// [time]'s date and time of day, in the school's time zone.
  static tz.TZDateTime _inSchoolTime(DateTime time) => tz.TZDateTime(
    tz.local,
    time.year,
    time.month,
    time.day,
    time.hour,
    time.minute,
  );

  @override
  Future<void> cancelAll() => _serial(_plugin.cancelAll);
}
