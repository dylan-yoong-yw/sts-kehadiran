import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/app_settings.dart';
import 'package:sts_kehadiran/models/lesson.dart';
import 'package:sts_kehadiran/screens/shared/settings/class_reminders_screen.dart';
import 'package:sts_kehadiran/screens/teacher/class_reminder_scope.dart';
import 'package:sts_kehadiran/services/reminder_service.dart';
import 'package:sts_kehadiran/services/settings_service.dart';
import 'package:sts_kehadiran/services/timetable_service.dart';
import 'package:sts_kehadiran/state/app_settings_controller.dart';
import 'package:sts_kehadiran/state/user_profile_controller.dart';

import 'fakes/fake_auth_service.dart';
import 'fakes/fake_profile_service.dart';

const _uid = 'teacher-1';

const _maths = Lesson(
  subject: 'Mathematics',
  className: '5 Bijak',
  start: TimeOfDay(hour: 8, minute: 0),
  end: TimeOfDay(hour: 9, minute: 0),
);

/// The reminders page above a [ClassReminderScope], as in the teacher's
/// app, with one lesson in the timetable.
Widget _app({
  required InMemorySettingsService settings,
  required InMemoryReminderService reminders,
}) => MultiProvider(
  providers: [
    Provider<ReminderService>.value(value: reminders),
    Provider<TimetableService>.value(
      value: InMemoryTimetableService(sampleWeek: const [_maths]),
    ),
    ChangeNotifierProvider(
      create: (_) =>
          UserProfileController(service: FakeProfileService(), uid: _uid),
    ),
    ChangeNotifierProvider(
      create: (_) => AppSettingsController(
        auth: FakeAuthService.signedIn(),
        service: settings,
      ),
    ),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    home: const ClassReminderScope(child: ClassRemindersScreen()),
  ),
);

void main() {
  testWidgets('reminders are on by default and scheduled', (tester) async {
    final reminders = InMemoryReminderService();
    await tester.pumpWidget(
      _app(settings: InMemorySettingsService(), reminders: reminders),
    );
    await tester.pumpAndSettle();

    final toggle = tester.widget<SwitchListTile>(
      find.byKey(const Key('reminders-switch')),
    );
    expect(toggle.value, isTrue);
    expect(find.byKey(const Key('reminders-on')), findsOneWidget);
    expect(reminders.scheduled, isNotEmpty);
  });

  testWidgets('turning reminders off removes them and saves it', (
    tester,
  ) async {
    final settings = InMemorySettingsService();
    final reminders = InMemoryReminderService();
    await tester.pumpWidget(_app(settings: settings, reminders: reminders));
    await tester.pumpAndSettle();
    expect(reminders.scheduled, isNotEmpty);

    await tester.tap(find.byKey(const Key('reminders-switch')));
    await tester.pumpAndSettle();

    expect(settings.settingsOf(_uid).classReminders, isFalse);
    expect(reminders.scheduled, isEmpty);
    expect(find.byKey(const Key('reminders-turned-off')), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);

    // On again: scheduled again.
    await tester.tap(find.byKey(const Key('reminders-switch')));
    await tester.pumpAndSettle();
    expect(settings.settingsOf(_uid).classReminders, isTrue);
    expect(reminders.scheduled, isNotEmpty);
    expect(find.byKey(const Key('reminders-on')), findsOneWidget);
  });

  testWidgets('a teacher who turned reminders off gets none on sign-in', (
    tester,
  ) async {
    final reminders = InMemoryReminderService();
    await tester.pumpWidget(
      _app(
        settings: InMemorySettingsService(
          initial: {_uid: const AppSettings(classReminders: false)},
        ),
        reminders: reminders,
      ),
    );
    await tester.pumpAndSettle();

    expect(reminders.scheduled, isEmpty);
    expect(find.byKey(const Key('reminders-turned-off')), findsOneWidget);
  });

  testWidgets('shows how to allow blocked notifications while on', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        settings: InMemorySettingsService(),
        reminders: InMemoryReminderService(allowed: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reminders-off')), findsOneWidget);
    expect(find.text('Allow notifications'), findsOneWidget);
  });
}
