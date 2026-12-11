import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../services/my_classes_service.dart';
import '../../services/register_service.dart';
import '../../services/reminder_service.dart';
import '../../services/timetable_service.dart';
import '../../state/user_profile_controller.dart';

/// Keeps the signed-in teacher's class reminders in step with their
/// timetable, and the warnings for unsubmitted morning attendance in step
/// with today's registers, while [child] is shown (FR-07). Removes them all
/// when it is gone, i.e. on sign-out.
///
/// Does nothing when no [ReminderService] is provided, as in widget tests.
class ClassReminderScope extends StatefulWidget {
  const ClassReminderScope({super.key, required this.child});

  final Widget child;

  @override
  State<ClassReminderScope> createState() => _ClassReminderScopeState();
}

class _ClassReminderScopeState extends State<ClassReminderScope> {
  ReminderSync? _sync;
  AttendanceAlertSync? _alerts;

  @override
  void initState() {
    super.initState();
    final reminders = context.read<ReminderService?>();
    final timetable = context.read<TimetableService?>();
    final profile = context.read<UserProfileController?>();
    if (reminders == null || timetable == null || profile == null) return;

    _sync = ReminderSync(timetable: timetable, reminders: reminders)
      ..start(profile.uid);
    final classes = context.read<MyClassesService?>();
    final registers = context.read<RegisterService?>();
    if (classes != null && registers != null) {
      _alerts = AttendanceAlertSync(
        classes: classes,
        registers: registers,
        reminders: reminders,
      )..start();
    }
    // Reminders are scheduled either way; Android shows them once allowed.
    unawaited(reminders.requestPermission());
  }

  @override
  void dispose() {
    unawaited(_alerts?.stop());
    unawaited(_sync?.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
