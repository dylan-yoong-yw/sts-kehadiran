import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../services/reminder_service.dart';
import '../../services/timetable_service.dart';
import '../../state/user_profile_controller.dart';

/// Keeps the signed-in teacher's class reminders in step with their
/// timetable while [child] is shown (FR-07), and removes them when it is
/// gone, i.e. on sign-out.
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

  @override
  void initState() {
    super.initState();
    final reminders = context.read<ReminderService?>();
    final timetable = context.read<TimetableService?>();
    final profile = context.read<UserProfileController?>();
    if (reminders == null || timetable == null || profile == null) return;

    _sync = ReminderSync(timetable: timetable, reminders: reminders)
      ..start(profile.uid);
    // Reminders are scheduled either way; Android shows them once allowed.
    unawaited(reminders.requestPermission());
  }

  @override
  void dispose() {
    unawaited(_sync?.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
