import 'dart:typed_data';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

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
  Future<void> scheduleWeekly(List<LessonReminder> reminders) async {
    await _ready;
    await _plugin.cancelAll();
    // Exact alarms keep reminders within the minute (SRS O3). Without them
    // Android may deliver a few minutes late, which beats no reminder.
    final exact = await _android?.canScheduleExactNotifications() ?? true;
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final now = tz.TZDateTime.now(tz.local);
    for (final reminder in reminders) {
      final next = reminder.nextAfter(now);
      await _plugin.zonedSchedule(
        id: reminder.id,
        title: reminder.title,
        body: reminder.body,
        scheduledDate: tz.TZDateTime(
          tz.local,
          next.year,
          next.month,
          next.day,
          next.hour,
          next.minute,
        ),
        notificationDetails: _details,
        androidScheduleMode: mode,
        // Repeat on the same weekday and time every week.
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await _ready;
    await _plugin.cancelAll();
  }
}
