import 'dart:io';

import 'package:sts_kehadiran/screens/shared/contact_parents_screen.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/date_format.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/admin_agenda.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/day_submissions.dart';
import 'package:sts_kehadiran/models/teacher.dart';
import 'package:sts_kehadiran/screens/admin/admin_shell.dart';
import 'package:sts_kehadiran/screens/admin/class_detail_screen.dart';
import 'package:sts_kehadiran/screens/admin/classes_menu_screen.dart';
import 'package:sts_kehadiran/screens/admin/manage_classes_screen.dart';
import 'package:sts_kehadiran/screens/admin/monthly_report_screen.dart';
import 'package:sts_kehadiran/screens/admin/student_management_screen.dart';
import 'package:sts_kehadiran/screens/admin/submissions_screen.dart';
import 'package:sts_kehadiran/screens/shared/profile_screen.dart';
import 'package:sts_kehadiran/screens/shared/student_details_screen.dart';
import 'package:sts_kehadiran/services/attendance_service.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/admin_agenda_service.dart';
import 'package:sts_kehadiran/services/auth_service.dart';
import 'package:sts_kehadiran/services/school_admin_service.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';
import 'package:sts_kehadiran/widgets/dashboard_widgets.dart';
import 'package:sts_kehadiran/widgets/placeholder_page.dart';

import 'fakes/fake_admin_agenda_service.dart';
import 'fakes/fake_auth_service.dart';
import 'fakes/fake_profile_service.dart';
import 'fakes/fake_teacher_service.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

/// Wednesday, as in the design.
final _wednesday = DateTime(2026, 10, 21, 8);

const _agendaItems = [
  '3 registers awaiting processing',
  '2 classes not yet submitted today',
];
const _quickActions = [
  'View Attendance Submission',
  'Contact Parents',
  'Manage Classes',
];
const _tabs = ['Home', 'Submissions', 'Classes', 'Profile'];

/// The admin interface on its own, with the sample agenda unless [agenda]
/// is given.
Widget _adminApp({
  AdminAgendaService agenda = const FixedAdminAgendaService(),
  AuthService? auth,
  DateTime Function()? now,
}) {
  final classes = fakeClasses();
  return MultiProvider(
    providers: [
      Provider<AdminAgendaService>.value(value: agenda),
      Provider<AttendanceService>.value(value: fakeAttendance()),
      Provider<ClassService>.value(value: classes),
      Provider<SchoolAdminService>.value(value: fakeSchoolAdmin(classes)),
      Provider<TeacherService>.value(
        value: FakeTeacherService(
          classes: classes,
          teachers: const [Teacher(id: 't1', title: 'Mr.', name: 'Ali')],
        ),
      ),
    ],
    child: AuthScope(
      service: auth ?? FakeAuthService.signedIn(),
      child: withProfile(
        profile: adminAdam,
        MaterialApp(
          theme: AppTheme.light(),
          home: AdminShell(
            adminUid: testAdminUid,
            adminName: 'Mr. Adam',
            now: now ?? () => _wednesday,
          ),
        ),
      ),
    ),
  );
}

Future<void> _pumpAdmin(
  WidgetTester tester, {
  AdminAgendaService agenda = const FixedAdminAgendaService(),
  AuthService? auth,
  DateTime Function()? now,
}) async {
  await tester.pumpWidget(_adminApp(agenda: agenda, auth: auth, now: now));
  await tester.pump();
}

Future<void> _scrollToBottom(WidgetTester tester) async {
  await tester.drag(
    find.byKey(const Key('admin-home-scroll')),
    const Offset(0, -4000),
  );
  await tester.pumpAndSettle();
}

NavigationBar _navigationBar(WidgetTester tester) =>
    tester.widget<NavigationBar>(find.byType(NavigationBar));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // Real font metrics, as in widget_test.dart.
    final font = FontLoader('Roboto');
    font.addFont(
      File('test/fixtures/fonts/Roboto-Regular.ttf')
          .readAsBytes()
          .then(ByteData.sublistView),
    );
    await font.load();
  });

  group('AgendaItem', () {
    test('uses singular and plural wording', () {
      expect(
        const AgendaItem(
          kind: AgendaItemKind.awaitingProcessing,
          count: 1,
        ).text,
        '1 register awaiting processing',
      );
      expect(
        const AgendaItem(kind: AgendaItemKind.notSubmitted, count: 1).text,
        '1 class not yet submitted today',
      );
      expect(sampleAgenda.items.map((item) => item.text), _agendaItems);
    });

    test('says how many classes have submitted', () {
      expect(
        const SubmissionProgress(submitted: 6, expected: 8).text,
        '6 of 8 classes submitted today',
      );
      expect(
        const SubmissionProgress(submitted: 0, expected: 1).text,
        '0 of 1 class submitted today',
      );
    });

    test('is counted from the day’s submissions', () {
      final agenda = AdminAgenda.forDay(
        DaySubmissions.from(const [], const [
          SchoolClass(id: 'c1', name: '5 Bijak', teacherId: 't1'),
          SchoolClass(id: 'c2', name: '1 Amanah'),
        ]),
      );
      expect(agenda.progress?.text, '0 of 1 class submitted today');
      expect(agenda.pending.single.text, '1 class not yet submitted today');
      // No class has a teacher, so none is expected to submit.
      expect(
        AdminAgenda.forDay(DaySubmissions.from(const [], const [])).progress,
        isNull,
      );
    });

    test('leaves out items with nothing to do', () {
      const agenda = AdminAgenda([
        AgendaItem(kind: AgendaItemKind.awaitingProcessing, count: 0),
        AgendaItem(kind: AgendaItemKind.notSubmitted, count: 4),
      ]);
      expect(agenda.pending.map((item) => item.kind), [
        AgendaItemKind.notSubmitted,
      ]);
    });
  });

  testWidgets('Home shows the title, greeting, date and agenda', (
    tester,
  ) async {
    await _pumpAdmin(tester);
    expect(find.text('STS Kehadiran'), findsOneWidget);
    expect(find.text('Hello, Mr. Adam'), findsOneWidget);
    expect(find.text('Wednesday, 21 October 2026'), findsOneWidget);
    expect(find.text('Today’s agenda'), findsOneWidget);
    for (final item in ['6 of 8 classes submitted today', ..._agendaItems]) {
      expect(find.text(item), findsOneWidget);
      // Body text is at least 16 sp.
      final style = tester.widget<Text>(find.text(item)).style!;
      expect(style.fontSize, greaterThanOrEqualTo(16));
    }
    expect(find.text('Go to Attendance Submission'), findsOneWidget);
    expect(find.text('Quick Actions'), findsOneWidget);
    for (final action in _quickActions) {
      expect(find.text(action), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('The date comes from the device clock by default', (
    tester,
  ) async {
    await tester.pumpWidget(
      Provider<AdminAgendaService>.value(
        value: const FixedAdminAgendaService(),
        child: withProfile(
          profile: adminAdam,
          MaterialApp(
            theme: AppTheme.light(),
            home: const AdminShell(
              adminUid: testAdminUid,
              adminName: 'Mr. Adam',
            ),
          ),
        ),
      ),
    );
    expect(find.text(DateFormats.long(DateTime.now())), findsOneWidget);
  });

  group('Today’s agenda', () {
    testWidgets('shows a spinner while loading', (tester) async {
      await _pumpAdmin(tester, agenda: FakeAdminAgendaService());
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(_agendaItems.first), findsNothing);
      // The button works before the agenda has loaded.
      expect(find.text('Go to Attendance Submission'), findsOneWidget);
    });

    testWidgets('shows an error with a working retry', (tester) async {
      final agenda = FakeAdminAgendaService();
      await _pumpAdmin(tester, agenda: agenda);
      agenda.fail();
      await tester.pump();
      expect(find.text('Couldn’t load today’s agenda.'), findsOneWidget);
      final retry = find.widgetWithText(TextButton, 'Try again');
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));

      await tester.tap(retry);
      await tester.pump();
      expect(agenda.requests, 2);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      agenda.emit(sampleAgenda);
      await tester.pump();
      expect(find.text(_agendaItems.first), findsOneWidget);
      expect(find.text('Couldn’t load today’s agenda.'), findsNothing);
    });

    testWidgets('says when nothing needs attention', (tester) async {
      final agenda = FakeAdminAgendaService();
      await _pumpAdmin(tester, agenda: agenda);
      agenda.emit(
        const AdminAgenda(
          [],
          progress: SubmissionProgress(submitted: 8, expected: 8),
        ),
      );
      await tester.pump();
      expect(
        find.text('Nothing needs your attention right now.'),
        findsOneWidget,
      );
      // How many submitted stays visible.
      expect(find.text('8 of 8 classes submitted today'), findsOneWidget);
    });

    testWidgets('updates when the counts change', (tester) async {
      final agenda = FakeAdminAgendaService();
      await _pumpAdmin(tester, agenda: agenda);
      agenda.emit(sampleAgenda);
      await tester.pump();
      agenda.emit(
        const AdminAgenda([
          AgendaItem(kind: AgendaItemKind.awaitingProcessing, count: 1),
          AgendaItem(kind: AgendaItemKind.notSubmitted, count: 0),
        ]),
      );
      await tester.pump();
      expect(find.text('1 register awaiting processing'), findsOneWidget);
      expect(find.textContaining('not yet submitted'), findsNothing);
    });
  });

  testWidgets('"Go to Attendance Submission" opens today’s submissions', (
    tester,
  ) async {
    await _pumpAdmin(tester);
    final button = find.byKey(const Key('go-to-submissions'));
    expect(tester.getSize(button).height, greaterThanOrEqualTo(56));
    expect(tester.getSize(button).width, greaterThan(300));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(_navigationBar(tester).selectedIndex, 1);
    expect(find.byType(SubmissionsScreen).hitTestable(), findsOneWidget);
    expect(find.text('Today’s submission'), findsOneWidget);
  });

  testWidgets('"View Attendance Submission" opens today’s submissions', (
    tester,
  ) async {
    await _pumpAdmin(tester);
    final tile = find.ancestor(
      of: find.text('View Attendance Submission'),
      matching: find.byType(QuickActionTile),
    );
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(_navigationBar(tester).selectedIndex, 1);
    expect(find.byType(SubmissionsScreen).hitTestable(), findsOneWidget);
  });

  testWidgets('Contact Parents opens the directory and returns', (
    tester,
  ) async {
    await _pumpAdmin(tester);
    final tile = find.ancestor(
      of: find.text('Contact Parents'),
      matching: find.byType(QuickActionTile),
    );
    await tester.ensureVisible(tile);
    expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(tile).width, greaterThanOrEqualTo(48));
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.byType(ContactParentsScreen), findsOneWidget);
    expect(find.text('No active students in this class.'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 Bijak').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('contact-parents-list')), findsOneWidget);
    expect(find.text('Alvin Jong'), findsOneWidget);
    expect(find.text('No phone number'), findsWidgets);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(ContactParentsScreen), findsNothing);
  });

  testWidgets('The navigation bar has four labelled destinations', (
    tester,
  ) async {
    await _pumpAdmin(tester);
    final bar = _navigationBar(tester);
    expect(bar.destinations, hasLength(4));
    for (final label in _tabs) {
      expect(find.text(label).hitTestable(), findsOneWidget);
    }
    for (final tooltip in [
      'Home',
      'Attendance Submission',
      'Classes',
      'Profile',
    ]) {
      final item = find.byTooltip(tooltip);
      expect(item, findsOneWidget);
      expect(tester.getSize(item).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(item).height, greaterThanOrEqualTo(48));
    }
  });

  group('Classes tab', () {
    final field = find.byKey(const Key('student-class-field'));
    final menu = find.byType(ClassesMenuScreen);

    Future<void> openTab(WidgetTester tester, String tab) async {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
    }

    Future<void> openStudentList(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('view-student-list')));
      await tester.pumpAndSettle();
      expect(find.byType(StudentManagementScreen).hitTestable(), findsOne);
    }

    Future<void> choose(WidgetTester tester, String className) async {
      await tester.tap(field);
      await tester.pumpAndSettle();
      await tester.tap(find.text(className));
      await tester.pumpAndSettle();
    }

    Future<void> openDetails(WidgetTester tester, String name) async {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(find.byType(StudentDetailsScreen).hitTestable(), findsOneWidget);
    }

    Future<void> tapManageClasses(WidgetTester tester) async {
      final tile = find.ancestor(
        of: find.text('Manage Classes'),
        matching: find.byType(QuickActionTile),
      );
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
    }

    void expectChosen(WidgetTester tester, String className) => expect(
      find.descendant(of: field, matching: find.text(className)).hitTestable(),
      findsOneWidget,
    );

    testWidgets('opens on the Classes menu and returns Home', (tester) async {
      // A phone screen: the menu's tiles all fit on it without scrolling.
      setScreen(tester, const Size(390, 844));
      await _pumpAdmin(tester);
      await openTab(tester, 'Classes');
      expect(_navigationBar(tester).selectedIndex, 2);
      expect(menu.hitTestable(), findsOneWidget);
      expect(find.text('Classes').hitTestable(), findsNWidgets(2));
      for (final option in [
        'View Student List',
        'Manage Classes',
        'Transfer Student Record',
        'Assign Teacher To Class',
        'Remove Teacher From Class',
        'Generate Monthly Report',
      ]) {
        expect(find.text(option).hitTestable(), findsOneWidget);
      }
      expect(find.byType(BackButton), findsNothing);
      expect(find.text('Classes is under development.'), findsNothing);
      expect(find.text('Hello, Mr. Adam').hitTestable(), findsNothing);

      await openTab(tester, 'Home');
      expect(find.text('Hello, Mr. Adam').hitTestable(), findsOneWidget);
    });

    testWidgets('Generate Monthly Report opens the report page above the '
        'navigation bar', (tester) async {
      setScreen(tester, const Size(390, 844));
      await _pumpAdmin(tester);
      await openTab(tester, 'Classes');
      await tester.tap(find.byKey(const Key('monthly-report')));
      await tester.pumpAndSettle();
      expect(find.byType(MonthlyReportScreen).hitTestable(), findsOneWidget);
      expect(find.text('Monthly Report').hitTestable(), findsOneWidget);
      // Opened on the Classes tab's own pages: the bar stays.
      expect(find.byType(NavigationBar).hitTestable(), findsOneWidget);
      expect(_navigationBar(tester).selectedIndex, 2);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(MonthlyReportScreen), findsNothing);
      expect(menu.hitTestable(), findsOneWidget);
    });

    testWidgets('is built only once opened', (tester) async {
      await _pumpAdmin(tester);
      expect(find.byType(ClassesMenuScreen, skipOffstage: false), findsNothing);
      await openTab(tester, 'Classes');
      expect(menu, findsOneWidget);
    });

    testWidgets('the student list opens with a back button to the menu', (
      tester,
    ) async {
      await _pumpAdmin(tester);
      await openTab(tester, 'Classes');
      await openStudentList(tester);
      expect(
        find.text('Choose a class to see its students.').hitTestable(),
        findsOneWidget,
      );
      expect(find.byType(NavigationBar).hitTestable(), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(StudentManagementScreen), findsNothing);
      expect(menu.hitTestable(), findsOneWidget);
    });

    testWidgets('keeps the chosen class while switching tabs', (tester) async {
      await _pumpAdmin(tester);
      await openTab(tester, 'Classes');
      await openStudentList(tester);
      await choose(tester, '5 Bijak');
      await openTab(tester, 'Home');
      await openTab(tester, 'Profile');
      await openTab(tester, 'Classes');
      expectChosen(tester, '5 Bijak');
      expect(find.text('Alvin Jong').hitTestable(), findsOneWidget);
    });

    testWidgets('details keep the navigation bar; tapping Classes again '
        'returns to the menu', (tester) async {
      await _pumpAdmin(tester);
      await openTab(tester, 'Classes');
      await openStudentList(tester);
      await choose(tester, '5 Bijak');
      await openDetails(tester, 'Alvin Jong');
      expect(find.byType(NavigationBar).hitTestable(), findsOneWidget);

      // Other tabs leave the details open.
      await openTab(tester, 'Home');
      await openTab(tester, 'Classes');
      expect(find.byType(StudentDetailsScreen).hitTestable(), findsOneWidget);

      await openTab(tester, 'Classes');
      expect(find.byType(StudentDetailsScreen), findsNothing);
      expect(find.byType(StudentManagementScreen), findsNothing);
      expect(menu.hitTestable(), findsOneWidget);
    });

    testWidgets('the back gesture closes details first, then the list', (
      tester,
    ) async {
      await _pumpAdmin(tester);
      await openTab(tester, 'Classes');
      await openStudentList(tester);
      await choose(tester, '5 Bijak');
      await openDetails(tester, 'Alvin Jong');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(StudentDetailsScreen), findsNothing);
      expect(_navigationBar(tester).selectedIndex, 2);
      expectChosen(tester, '5 Bijak');

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(StudentManagementScreen), findsNothing);
      expect(menu.hitTestable(), findsOneWidget);

      // Only the Classes tab closed pages: Submissions still has its hub.
      await openTab(tester, 'Submissions');
      expect(find.byType(SubmissionsScreen).hitTestable(), findsOneWidget);
    });

    testWidgets('Manage Classes on Home opens Manage Classes over the menu', (
      tester,
    ) async {
      await _pumpAdmin(tester);
      await tapManageClasses(tester);
      expect(_navigationBar(tester).selectedIndex, 2);
      expect(find.byType(PlaceholderPage), findsNothing);
      expect(find.byType(ManageClassesScreen).hitTestable(), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(ManageClassesScreen), findsNothing);
      expect(menu.hitTestable(), findsOneWidget);
    });

    testWidgets('Manage Classes on Home shows from the first frame, without '
        'the menu', (tester) async {
      setScreen(tester, const Size(390, 844));
      await _pumpAdmin(tester);
      final tile = find.ancestor(
        of: find.text('Manage Classes'),
        matching: find.byType(QuickActionTile),
      );

      Future<void> expectShownAtOnce() async {
        await tester.tap(tile);
        // One frame, with no time for an animation.
        await tester.pump();
        expect(_navigationBar(tester).selectedIndex, 2);
        expect(menu, findsNothing);
        expect(find.byType(ManageClassesScreen), findsOneWidget);
        expect(tester.getTopLeft(find.byType(ManageClassesScreen)).dx, 0);
        await tester.pump(const Duration(milliseconds: 100));
        expect(menu, findsNothing);
        await tester.pumpAndSettle();
        expect(find.byType(ManageClassesScreen).hitTestable(), findsOneWidget);
      }

      // The first time, the tab is built with the page open.
      await expectShownAtOnce();

      // Again with a class still open in the tab.
      await tester.tap(find.byKey(const Key('class-5-bijak')));
      await tester.pumpAndSettle();
      await openTab(tester, 'Home');
      await expectShownAtOnce();

      // Again from the menu.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(menu.hitTestable(), findsOneWidget);
      await openTab(tester, 'Home');
      await expectShownAtOnce();
    });

    testWidgets('Manage Classes on Home starts afresh each time', (
      tester,
    ) async {
      await _pumpAdmin(tester);
      await tapManageClasses(tester);
      await tester.tap(find.byKey(const Key('class-5-bijak')));
      await tester.pumpAndSettle();
      expect(find.byType(ClassDetailScreen).hitTestable(), findsOneWidget);

      await openTab(tester, 'Home');
      await tapManageClasses(tester);
      expect(find.byType(ClassDetailScreen), findsNothing);
      expect(find.byType(ManageClassesScreen), findsOneWidget);
      expect(find.byType(ManageClassesScreen).hitTestable(), findsOneWidget);
    });

    testWidgets('fits at 360x640 with text x2, the list scrolling under '
        'the field', (tester) async {
      setScreen(tester, const Size(360, 640), textScale: 2);
      await _pumpAdmin(tester);
      await openTab(tester, 'Classes');
      expect(tester.takeException(), isNull);
      await openStudentList(tester);
      await choose(tester, '5 Bijak');
      expect(tester.takeException(), isNull);
      await tester.drag(
        find.byKey(const Key('student-list')),
        const Offset(0, -4000),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tan Mei Ling').hitTestable(), findsOneWidget);
      expect(field.hitTestable(), findsOneWidget);
      expect(find.byType(NavigationBar).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('The Profile tab shows the admin’s profile and returns Home', (
    tester,
  ) async {
    await _pumpAdmin(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(_navigationBar(tester).selectedIndex, 3);
    final screen = find.byType(ProfileScreen);
    expect(screen, findsOneWidget);
    for (final text in ['My Profile', 'Mr. Adam', 'Administrator']) {
      expect(
        find.descendant(of: screen, matching: find.text(text)),
        findsOneWidget,
      );
    }
    expect(find.text('Homeroom teacher of:'), findsNothing);
    expect(find.text('Profile is under development.'), findsNothing);
    expect(find.text('Hello, Mr. Adam').hitTestable(), findsNothing);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Mr. Adam').hitTestable(), findsOneWidget);
  });

  testWidgets('Profile signs the admin out after confirming', (tester) async {
    final auth = FakeAuthService.signedIn();
    await _pumpAdmin(tester, auth: auth);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await scrollToSignOut(tester);
    final signOut = find.byKey(const Key('sign-out'));
    expect(tester.getSize(signOut).height, greaterThanOrEqualTo(48));
    await tester.tap(signOut);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign Out'));
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNull);
  });

  for (final size in phoneSizes) {
    for (final scale in textScales) {
      testWidgets('Admin home has no overflow at $size, text x$scale', (
        tester,
      ) async {
        setScreen(tester, size, textScale: scale);
        await _pumpAdmin(tester);
        final navBefore = tester.getCenter(find.text('Home'));
        await _scrollToBottom(tester);
        for (final action in _quickActions) {
          expect(find.text(action).hitTestable(), findsOneWidget);
        }
        // The navigation bar stays put and its labels stay on one line.
        expect(tester.getCenter(find.text('Home')), navBefore);
        final lineHeight = tester.getSize(find.text('Home')).height;
        for (final label in _tabs) {
          expect(tester.getSize(find.text(label)).height, lineHeight);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('The grown card still fits when the agenda loads later', (
    tester,
  ) async {
    setScreen(tester, const Size(390, 844), textScale: 1.3);
    final agenda = FakeAdminAgendaService();
    await _pumpAdmin(tester, agenda: agenda);
    agenda.emit(sampleAgenda);
    await tester.pump();
    expect(find.text(_agendaItems.last), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in phoneSizes.skip(1)) {
    testWidgets('At $size the agenda card fills the spare height', (
      tester,
    ) async {
      setScreen(tester, size);
      await _pumpAdmin(tester);
      // Everything fits without scrolling…
      final scroll = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(const Key('admin-home-scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scroll.position.maxScrollExtent, 0);
      // …with no empty band: the card ends one section gap above Quick
      // Actions, and Quick Actions end one gap above the navigation bar.
      final card = find.ancestor(
        of: find.text('Today’s agenda'),
        matching: find.byType(DashboardCard),
      );
      final quickActionsTop = tester.getTopLeft(find.text('Quick Actions')).dy;
      expect(
        quickActionsTop - tester.getBottomLeft(card).dy,
        moreOrLessEquals(AppSpacing.section),
      );
      final lastTileBottom = tester
          .getBottomLeft(
            find.ancestor(
              of: find.text('Manage Classes'),
              matching: find.byType(QuickActionTile),
            ),
          )
          .dy;
      final navTop = tester.getTopLeft(find.byType(NavigationBar)).dy;
      expect(navTop - lastTileBottom, moreOrLessEquals(AppSpacing.section));
      // The button sits at the bottom of the grown card.
      final buttonBottom = tester
          .getBottomLeft(find.byKey(const Key('go-to-submissions')))
          .dy;
      expect(
        tester.getBottomLeft(card).dy - buttonBottom,
        moreOrLessEquals(AppSpacing.card),
      );
    });
  }
}
