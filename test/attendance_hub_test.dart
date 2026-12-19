import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/data/mock_attendance.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/screens/admin/admin_shell.dart';
import 'package:sts_kehadiran/screens/admin/register_screen.dart';
import 'package:sts_kehadiran/screens/admin/submissions_screen.dart';
import 'package:sts_kehadiran/services/admin_agenda_service.dart';
import 'package:sts_kehadiran/services/attendance_service.dart';
import 'package:sts_kehadiran/services/auth_service.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';
import 'package:sts_kehadiran/widgets/gradient_button.dart';

import 'fakes/fake_attendance_service.dart';
import 'fakes/fake_auth_service.dart';
import 'fakes/fake_profile_service.dart';
import 'fakes/fake_teacher_service.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

/// The admin interface wired as in the app: the home agenda is counted
/// live from the same attendance and class services as the screens.
Future<void> _pumpShell(
  WidgetTester tester, {
  FakeAttendanceService? attendance,
}) async {
  final registers = attendance ?? fakeAttendance();
  final classes = fakeClasses();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<AdminAgendaService>.value(
          value: LiveAdminAgendaService(
            attendance: registers,
            classes: classes,
            now: () => testNow,
          ),
        ),
        Provider<AttendanceService>.value(value: registers),
        Provider<ClassService>.value(value: classes),
        Provider<TeacherService>.value(
          value: FakeTeacherService(
            classes: classes,
            teachers: MockAttendance.teachers,
          ),
        ),
      ],
      child: AuthScope(
        service: FakeAuthService.signedIn(),
        child: withProfile(
          profile: adminAdam,
          MaterialApp(
            theme: AppTheme.light(),
            home: AdminShell(
              adminUid: testAdminUid,
              adminName: 'Mr. Adam',
              now: () => testNow,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _openTab(WidgetTester tester) async {
  await tester.tap(find.text('Submissions'));
  await tester.pumpAndSettle();
}

Finder get _navBar => find.byType(NavigationBar).hitTestable();

void main() {
  setUpAll(loadTestFont);

  testWidgets('the Submissions tab opens directly on today’s submissions', (
    tester,
  ) async {
    await _pumpShell(tester);
    await _openTab(tester);
    expect(find.byType(SubmissionsScreen).hitTestable(), findsOneWidget);
    expect(find.text('Attendance'), findsOneWidget);
    expect(find.text('Today’s submission'), findsOneWidget);
    // The first page of the tab has nothing to go back to.
    expect(find.byType(BackButton), findsNothing);
    expect(_navBar, findsOneWidget);
  });

  testWidgets('tapping the open tab again returns to submissions', (
    tester,
  ) async {
    await _pumpShell(tester);
    await tester.tap(find.byKey(const Key('go-to-submissions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('register-${bijakRegister.id}')));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen).hitTestable(), findsOneWidget);

    await _openTab(tester);
    expect(find.byType(RegisterScreen), findsNothing);
    expect(find.byType(SubmissionsScreen).hitTestable(), findsOneWidget);
  });

  testWidgets('the tab keeps its page while another tab is open', (
    tester,
  ) async {
    await _pumpShell(tester);
    await _openTab(tester);
    await tester.tap(find.byKey(Key('register-${bijakRegister.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submissions'));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen).hitTestable(), findsOneWidget);
  });

  testWidgets('the system back gesture closes the tab’s pages first', (
    tester,
  ) async {
    await _pumpShell(tester);
    await _openTab(tester);
    await tester.tap(find.byKey(Key('register-${bijakRegister.id}')));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsNothing);
    expect(find.byType(SubmissionsScreen).hitTestable(), findsOneWidget);
  });

  testWidgets('back on another tab leaves the Submissions pages alone', (
    tester,
  ) async {
    await _pumpShell(tester);
    await tester.tap(find.byKey(const Key('go-to-submissions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('register-${bijakRegister.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('from home to processing a register and back', (tester) async {
    final attendance = fakeAttendance();
    await _pumpShell(tester, attendance: attendance);
    await tester.tap(find.byKey(const Key('go-to-submissions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('register-${bijakRegister.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('register-done')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Done').last);
    await tester.pumpAndSettle();

    expect(attendance.processed, [(bijakRegister.id, testAdminUid)]);
    expect(attendance[bijakRegister.id]!.status, RegisterStatus.processed);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Processed'), findsOneWidget);
  });

  testWidgets('the home agenda counts today’s registers live', (tester) async {
    // 5 Bijak has submitted; 5 Mesra, 5 Jujur and 5 Setia have not.
    final attendance = fakeAttendance();
    await _pumpShell(tester, attendance: attendance);
    expect(find.text('1 of 4 classes submitted today'), findsOneWidget);
    expect(find.text('1 register awaiting processing'), findsOneWidget);
    expect(find.text('3 classes not yet submitted today'), findsOneWidget);

    // A teacher submits.
    attendance.put(testRegister('5-mesra'));
    await tester.pump();
    expect(find.text('2 of 4 classes submitted today'), findsOneWidget);
    expect(find.text('2 registers awaiting processing'), findsOneWidget);
    expect(find.text('2 classes not yet submitted today'), findsOneWidget);
  });

  testWidgets('Done on a register updates the home agenda', (tester) async {
    await _pumpShell(tester);
    expect(find.text('1 register awaiting processing'), findsOneWidget);

    await tester.tap(find.byKey(const Key('go-to-submissions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('register-${bijakRegister.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('register-done')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Done').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    expect(find.textContaining('awaiting processing'), findsNothing);
    expect(
      find.text('3 classes not yet submitted today').hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('primary actions use the login screen’s gradient button', (
    tester,
  ) async {
    bool isGradient(Finder button) => find
        .ancestor(of: button, matching: find.byType(GradientButton))
        .evaluate()
        .isNotEmpty;
    await _pumpShell(tester);
    expect(isGradient(find.byKey(const Key('go-to-submissions'))), isTrue);
    await _openTab(tester);
    await tester.tap(find.byKey(Key('register-${bijakRegister.id}')));
    await tester.pumpAndSettle();
    expect(isGradient(find.byKey(const Key('register-done'))), isTrue);

    await tester.tap(find.text('Classes'));
    await tester.pumpAndSettle();
    final removeButton = find.byKey(const Key('remove-teacher'));
    await tester.ensureVisible(removeButton);
    await tester.pumpAndSettle();
    await tester.tap(removeButton);
    await tester.pumpAndSettle();
    // Removing keeps the error colour.
    expect(isGradient(find.byKey(const Key('remove-submit'))), isFalse);
  });

  testWidgets(
    'the Submissions tab meets tap target, label and contrast guidelines',
    (tester) async {
      await _pumpShell(tester);
      await _openTab(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    },
  );

  for (final size in phoneSizes) {
    for (final scale in textScales) {
      testWidgets(
        'the Submissions tab has no overflow at $size, text x$scale',
        (tester) async {
          setScreen(tester, size, textScale: scale);
          await _pumpShell(tester);
          await _openTab(tester);
          expect(find.byType(SubmissionsScreen).hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
