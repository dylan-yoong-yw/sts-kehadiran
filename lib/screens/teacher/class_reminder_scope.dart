import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../services/my_classes_service.dart';
import '../../services/register_service.dart';
import '../../services/reminder_service.dart';
import '../../services/timetable_service.dart';
import '../../state/app_settings_controller.dart';
import '../../state/user_profile_controller.dart';

/// Keeps the signed-in teacher's class reminders in step with their
/// timetable, and the warnings for unsubmitted morning attendance in step
/// with today's registers, while [child] is shown (FR-07). Removes them all
/// when it is gone, i.e. on sign-out.
///
/// Follows the teacher's on/off choice under Profile → Class Reminders
/// (`AppSettings.classReminders`): turning it off removes every reminder
/// and warning at once; turning it back on schedules them again.
///
/// Does nothing when no [ReminderService] is provided, as in widget tests.
class ClassReminderScope extends StatefulWidget {
  const ClassReminderScope({super.key, required this.child});

  final Widget child;

  @override
  State<ClassReminderScope> createState() => _ClassReminderScopeState();
}

class _ClassReminderScopeState extends State<ClassReminderScope> {
  ReminderService? _reminders;
  ReminderSync? _sync;
  AttendanceAlertSync? _alerts;
  AppSettingsController? _settings;
  String? _uid;

  /// Whether reminders are scheduled now.
  bool _running = false;

  @override
  void initState() {
    super.initState();
    final reminders = context.read<ReminderService?>();
    final timetable = context.read<TimetableService?>();
    final profile = context.read<UserProfileController?>();
    if (reminders == null || timetable == null || profile == null) return;

    _reminders = reminders;
    _uid = profile.uid;
    _sync = ReminderSync(timetable: timetable, reminders: reminders);
    final classes = context.read<MyClassesService?>();
    final registers = context.read<RegisterService?>();
    if (classes != null && registers != null) {
      _alerts = AttendanceAlertSync(
        classes: classes,
        registers: registers,
        reminders: reminders,
      );
    }
    // Without the settings (as in some tests), reminders stay on.
    _settings = context.read<AppSettingsController?>()?..addListener(_follow);
    _follow();
  }

  bool get _wanted => _settings?.settings.classReminders ?? true;

  /// Starts or stops the reminders to match the teacher's choice.
  void _follow() {
    if (_wanted == _running) return;
    _running = _wanted;
    if (_running) {
      _sync?.start(_uid!);
      _alerts?.start();
      // Reminders are scheduled either way; Android shows them once allowed.
      unawaited(_reminders?.requestPermission());
    } else {
      unawaited(_alerts?.stop());
      unawaited(_sync?.stop());
    }
  }

  @override
  void dispose() {
    _settings?.removeListener(_follow);
    unawaited(_alerts?.stop());
    unawaited(_sync?.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
