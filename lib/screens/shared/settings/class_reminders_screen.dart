import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme.dart';
import '../../../services/reminder_service.dart';
import 'settings_page.dart';

/// Profile → Class Reminders (teachers only; FR-07, A8): whether reminders
/// can be shown, and how to turn them on when notifications are blocked.
class ClassRemindersScreen extends StatefulWidget {
  const ClassRemindersScreen({super.key});

  static const title = 'Class Reminders';

  @override
  State<ClassRemindersScreen> createState() => _ClassRemindersScreenState();
}

class _ClassRemindersScreenState extends State<ClassRemindersScreen> {
  ReminderService? _service;

  /// Null when this device cannot show reminders.
  late Future<bool?> _enabled;

  @override
  void initState() {
    super.initState();
    _service = context.read<ReminderService?>();
    _enabled = _check();
  }

  Future<bool?> _check() async => _service?.areEnabled();

  Future<void> _allow() async {
    await _service?.requestPermission();
    if (mounted) setState(() => _enabled = _check());
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge
        ?.copyWith(color: AppColors.navy);
    return SettingsPage(
      title: ClassRemindersScreen.title,
      children: [
        FutureBuilder<bool?>(
          future: _enabled,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Checking class reminders',
                  ),
                ),
              );
            }
            return switch (snapshot.data) {
              true => SettingsCard(
                child: Text(
                  'Class reminders are on. Your phone vibrates one minute '
                  'before each lesson in your timetable, and at 7:25 AM on '
                  'school days if morning attendance isn’t submitted yet.',
                  key: const Key('reminders-on'),
                  style: style,
                ),
              ),
              false => SettingsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Class reminders are off because notifications are '
                      'blocked for STS Kehadiran, so you won’t be reminded '
                      'about lessons or unsubmitted attendance.',
                      key: const Key('reminders-off'),
                      style: style,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Tap Allow notifications. If nothing happens, open '
                      'your phone’s Settings → Apps → STS Kehadiran → '
                      'Notifications and turn them on.',
                      style: style,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _allow,
                      icon: const Icon(Icons.notifications_active_rounded),
                      label: const Text('Allow notifications'),
                    ),
                  ],
                ),
              ),
              null => SettingsCard(
                child: Text(
                  'Class reminders aren’t available on this device.',
                  style: style,
                ),
              ),
            };
          },
        ),
      ],
    );
  }
}
