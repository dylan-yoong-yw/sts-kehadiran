import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme.dart';
import '../../../services/reminder_service.dart';
import '../../../state/app_settings_controller.dart';
import 'settings_page.dart';

/// Profile → Class Reminders (teachers only; FR-07, A8): an on/off switch
/// for class reminders, saved to the teacher's account, and, while on,
/// whether the phone can show them and how to allow it when blocked.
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
    if (!mounted) return;
    setState(() {
      _enabled = _check();
    });
  }

  Future<void> _turn(bool on) async {
    final controller = context.read<AppSettingsController>();
    final saved = await controller.save(
      controller.settings.copyWith(classReminders: on),
    );
    if (!mounted) return;
    if (!saved) {
      showSettingsMessage(
        context,
        'Couldn’t save your setting. Check your connection and try again.',
      );
    } else if (on) {
      // Turning on asks for notifications if not yet decided.
      setState(() {
        _enabled = _check();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final on = context.watch<AppSettingsController>().settings.classReminders;
    final text = Theme.of(context).textTheme;
    final style = text.bodyLarge?.copyWith(color: AppColors.navy);
    return SettingsPage(
      title: ClassRemindersScreen.title,
      children: [
        SettingsCard(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: SwitchListTile(
            key: const Key('reminders-switch'),
            value: on,
            onChanged: _turn,
            title: Text(
              'Class reminders',
              style: text.titleSmall?.copyWith(color: AppColors.navy),
            ),
            subtitle: Text(
              on ? 'On' : 'Off',
              style: text.bodyMedium?.copyWith(color: AppColors.navyMuted),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.section),
        if (!on)
          SettingsCard(
            child: Text(
              'You won’t be reminded about lessons or unsubmitted '
              'attendance. Turn class reminders on to get them again.',
              key: const Key('reminders-turned-off'),
              style: style,
            ),
          )
        else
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
                    'Your phone vibrates one minute before each lesson in '
                    'your timetable, and at 7:25 AM on school days if '
                    'morning attendance isn’t submitted yet.',
                    key: const Key('reminders-on'),
                    style: style,
                  ),
                ),
                false => SettingsCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Notifications are blocked for STS Kehadiran, so '
                        'reminders can’t be shown yet.',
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
