import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/screens/teacher/teacher_shell.dart';
import 'package:sts_kehadiran/services/my_classes_service.dart';
import 'package:sts_kehadiran/widgets/attendance_widgets.dart';
import 'package:sts_kehadiran/widgets/dashboard_widgets.dart';
import 'package:sts_kehadiran/widgets/schedule_widgets.dart';
import 'package:sts_kehadiran/data/mock_schedule.dart';
import 'package:sts_kehadiran/services/timetable_service.dart';

import 'fakes/fake_attendance_service.dart';
import 'fakes/fake_auth_service.dart';
import 'fakes/fake_class_service.dart';
import 'fakes/fake_my_classes_service.dart';
import 'helpers/test_app.dart';

/// The signed-in teacher's classes ([withProfile] signs in `test-user`),
/// and one class of another teacher, which the dashboard must not show.
FakeClassService _classes() => FakeClassService(
  classes: const [
    SchoolClass(id: '3-bestari', name: '3 Bestari', teacherId: 'test-user'),
    SchoolClass(id: '4-cemerlang', name: '4 Cemerlang', teacherId: 'test-user'),
    SchoolClass(id: '5-mesra', name: '5 Mesra', teacherId: 'someone-else'),
  ],
);

/// A register submitted for [classId] on the day of [day].
AttendanceRegister _register(String classId, String name, DateTime day) =>
    AttendanceRegister(
      classId: classId,
      className: name,
      date: day,
      teacherId: 'test-user',
      submittedAt: day,
    );

/// The dashboard on its own, at a fixed time so "next lesson" is stable,
/// with the sample lessons on that day of the week. The teacher has the
/// classes of [classes] (by default [_classes], with 4 Cemerlang's register
/// submitted) and registers in [attendance].
Widget _dashboardAt(
  DateTime time, {
  FakeClassService? classes,
  MyClassesService? myClasses,
  FakeAttendanceService? attendance,
}) => withProfile(
  classes: classes ?? _classes(),
  myClasses: myClasses,
  attendance:
      attendance ??
      FakeAttendanceService(
        registers: [_register('4-cemerlang', '4 Cemerlang', time)],
      ),
  timetable: InMemoryTimetableService(
    sampleWeek: [
      for (final lesson in MockSchedule.lessons)
        lesson.copyWith(weekday: time.weekday),
    ],
  ),
  MaterialApp(
    theme: AppTheme.light(),
    home: TeacherShell(teacherName: 'Mr. Leong', now: () => time),
  ),
);

/// Pumps [_dashboardAt], then frames until the profile, timetable,
/// classes and registers load.
Future<void> _pumpDashboard(
  WidgetTester tester,
  DateTime time, {
  FakeClassService? classes,
  MyClassesService? myClasses,
  FakeAttendanceService? attendance,
}) async {
  await tester.pumpWidget(
    _dashboardAt(
      time,
      classes: classes,
      myClasses: myClasses,
      attendance: attendance,
    ),
  );
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

/// The status chip shown in [className]'s row of Today's Attendance.
Finder _statusOf(String className, String status) => find.descendant(
  of: find.widgetWithText(ClassAttendanceRow, className),
  matching: find.text(status),
);

DateTime _at(int hour, [int minute = 0]) =>
    DateTime(2026, 11, 11, hour, minute);

Future<void> _scrollToBottom(WidgetTester tester) async {
  await tester.drag(
    find.byKey(const Key('dashboard-scroll')),
    const Offset(0, -4000),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // Real font metrics keep the layout assertions representative of the
    // app. Ahem, Flutter's default test font, wraps text much more widely.
    final font = FontLoader('Roboto');
    font.addFont(
      File('test/fixtures/fonts/Roboto-Regular.ttf')
          .readAsBytes()
          .then(ByteData.sublistView),
    );
    await font.load();
  });

  testWidgets('Main screen shows sample data and the current date', (
    tester,
  ) async {
    await pumpApp(tester, FakeAuthService.signedIn());
    expect(find.text('STS Kehadiran'), findsOneWidget);
    expect(find.text('Hello, Mr. Leong'), findsOneWidget);
    final today = DateTime.now();
    expect(find.textContaining('${today.year}'), findsOneWidget);
    expect(find.text('Today’s Attendance'), findsOneWidget);
    expect(find.text('Today’s Schedule'), findsOneWidget);
    // Today's lessons from the sample timetable.
    for (final lesson in MockSchedule.week.where(
      (l) => l.weekday == today.weekday,
    )) {
      // Also shown in the Next lesson card when it is the next lesson.
      expect(find.text(lesson.subject), findsWidgets);
    }
    expect(find.textContaining('Have a great day'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('Today’s Attendance (FR-03)', () {
    testWidgets('shows the teacher’s classes with today’s status', (
      tester,
    ) async {
      await _pumpDashboard(tester, _at(9, 10));
      expect(find.text('Submit to the admin by 7:30 AM'), findsOneWidget);
      expect(_statusOf('3 Bestari', 'Not taken'), findsOneWidget);
      expect(_statusOf('4 Cemerlang', 'Submitted'), findsOneWidget);
      // Another teacher's class is not listed.
      expect(find.widgetWithText(ClassAttendanceRow, '5 Mesra'), findsNothing);
      expect(find.byType(ClassAttendanceRow), findsNWidgets(2));
      final button = tester.getSize(
        find.widgetWithText(FilledButton, 'Take Attendance'),
      );
      expect(button.height, greaterThanOrEqualTo(56));
    });

    testWidgets('a register for another day does not count as taken', (
      tester,
    ) async {
      final time = _at(9, 10);
      await _pumpDashboard(
        tester,
        time,
        attendance: FakeAttendanceService(
          registers: [
            _register(
              '3-bestari',
              '3 Bestari',
              time.subtract(const Duration(days: 1)),
            ),
          ],
        ),
      );
      expect(_statusOf('3 Bestari', 'Not taken'), findsOneWidget);
      expect(_statusOf('4 Cemerlang', 'Not taken'), findsOneWidget);
    });

    testWidgets('a register submitted later turns its class to Submitted', (
      tester,
    ) async {
      final time = _at(9, 10);
      final attendance = FakeAttendanceService();
      await _pumpDashboard(tester, time, attendance: attendance);
      expect(_statusOf('3 Bestari', 'Not taken'), findsOneWidget);

      attendance.put(_register('3-bestari', '3 Bestari', time));
      await tester.pump();
      expect(_statusOf('3 Bestari', 'Submitted'), findsOneWidget);
      expect(_statusOf('4 Cemerlang', 'Not taken'), findsOneWidget);
    });

    testWidgets('a class an admin assigns or removes shows at once', (
      tester,
    ) async {
      final classes = _classes();
      await _pumpDashboard(tester, _at(9, 10), classes: classes);
      classes.putClass(
        const SchoolClass(
          id: '5-mesra',
          name: '5 Mesra',
          teacherId: 'test-user',
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(_statusOf('5 Mesra', 'Not taken'), findsOneWidget);

      classes.putClass(const SchoolClass(id: '3-bestari', name: '3 Bestari'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.widgetWithText(ClassAttendanceRow, '3 Bestari'),
        findsNothing,
      );
      expect(find.byType(ClassAttendanceRow), findsNWidgets(2));
    });

    testWidgets('says when no classes are assigned, without Take Attendance', (
      tester,
    ) async {
      await _pumpDashboard(tester, _at(9, 10), classes: FakeClassService());
      expect(find.byKey(const Key('no-classes')), findsOneWidget);
      expect(find.text('Take Attendance'), findsNothing);
    });

    testWidgets('shows a spinner while the classes load', (tester) async {
      final classes = _classes();
      await _pumpDashboard(
        tester,
        _at(9, 10),
        classes: classes,
        myClasses: FakeMyClassesService(
          classes: classes,
          currentUid: () => 'test-user',
        )..loading = true,
      );
      expect(find.byType(LoadingIndicator), findsOneWidget);
      expect(find.byType(ClassAttendanceRow), findsNothing);
      expect(find.text('Take Attendance'), findsNothing);
    });

    testWidgets('offers to try again when the classes fail to load', (
      tester,
    ) async {
      final classes = _classes();
      final myClasses = FakeMyClassesService(
        classes: classes,
        currentUid: () => 'test-user',
      )..watchError = Exception('offline');
      await _pumpDashboard(
        tester,
        _at(9, 10),
        classes: classes,
        myClasses: myClasses,
      );
      expect(find.text('Couldn’t load your classes.'), findsOneWidget);
      expect(find.text('Take Attendance'), findsNothing);

      myClasses.watchError = null;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(_statusOf('3 Bestari', 'Not taken'), findsOneWidget);
      expect(find.text('Take Attendance'), findsOneWidget);
    });

    testWidgets('Take Attendance opens the Attendance tab', (tester) async {
      await _pumpDashboard(tester, _at(9, 10));
      await tester.tap(find.text('Take Attendance'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SimpleDialog), findsNothing);
    });
  });

  group('Next lesson card', () {
    Finder inCard(String text) => find.descendant(
      of: find.byKey(const Key('next-lesson')),
      matching: find.text(text),
    );

    testWidgets('shows the upcoming lesson and when it starts', (tester) async {
      await _pumpDashboard(tester, _at(9, 10));
      expect(inCard('Next lesson'), findsOneWidget);
      expect(inCard('Physics'), findsOneWidget);
      expect(inCard('5 Bijak · 9:30–10:30'), findsOneWidget);
      expect(inCard('Starts in 20 min'), findsOneWidget);
      final highlighted = tester.widget<LessonRow>(
        find.ancestor(
          of: find.text('5 Bijak').last,
          matching: find.byType(LessonRow),
        ),
      );
      expect(highlighted.highlighted, isTrue);
    });

    testWidgets('shows hours when the lesson is later', (tester) async {
      await _pumpDashboard(tester, _at(6, 45));
      expect(inCard('Mathematics'), findsOneWidget);
      expect(inCard('Starts in 1h 15 min'), findsOneWidget);
    });

    testWidgets('shows a lesson in progress as "Now"', (tester) async {
      await _pumpDashboard(tester, _at(8, 30));
      expect(inCard('Now'), findsOneWidget);
      expect(inCard('Mathematics'), findsOneWidget);
      expect(inCard('In progress · ends 9:00'), findsOneWidget);
    });

    testWidgets('says when today’s lessons are over', (tester) async {
      await _pumpDashboard(tester, _at(13));
      expect(inCard('No more lessons today'), findsOneWidget);
      expect(
        tester
            .widgetList<LessonRow>(find.byType(LessonRow))
            .where((row) => row.highlighted),
        isEmpty,
      );
    });
  });

  group('Quick Actions', () {
    const labels = ['View Reports', 'Contact Parents', 'Manage Classes'];

    List<Rect> tileRects(WidgetTester tester) => [
      for (final label in labels)
        tester.getRect(
          find.ancestor(
            of: find.text(label),
            matching: find.byType(QuickActionTile),
          ),
        ),
    ];

    testWidgets('are three large tiles side by side', (tester) async {
      setScreen(tester, const Size(390, 844));
      await _pumpDashboard(tester, _at(7));
      await _scrollToBottom(tester);
      final rects = tileRects(tester);
      for (final rect in rects) {
        expect(rect.top, rects.first.top);
        expect(rect.height, greaterThanOrEqualTo(112));
        expect(rect.width, greaterThanOrEqualTo(48));
      }
      expect(find.text('Message Parents'), findsNothing);
    });

    testWidgets('stack as full-width rows with large text', (tester) async {
      setScreen(tester, const Size(360, 640), textScale: 2);
      await _pumpDashboard(tester, _at(7));
      await _scrollToBottom(tester);
      final rects = tileRects(tester);
      for (final (i, rect) in rects.indexed) {
        expect(rect.width, rects.first.width);
        expect(rect.height, greaterThanOrEqualTo(48));
        if (i > 0) expect(rect.top, greaterThan(rects[i - 1].bottom));
      }
      expect(tester.takeException(), isNull);
    });
  });

  for (final size in phoneSizes) {
    for (final scale in textScales) {
      testWidgets('Dashboard has no overflow at $size, text x$scale', (
        tester,
      ) async {
        setScreen(tester, size, textScale: scale);
        await pumpApp(tester, FakeAuthService.signedIn());
        // The sample teacher's classes and their registers.
        await tester.pumpAndSettle();
        final navBefore = tester.getCenter(find.text('Home'));
        await _scrollToBottom(tester);
        // The last Quick Action is reachable.
        expect(find.text('Manage Classes').hitTestable(), findsOneWidget);
        // The navigation bar stays put while the content scrolls.
        expect(tester.getCenter(find.text('Home')), navBefore);
        // Every navigation label stays on one line (none wraps).
        final lineHeight = tester.getSize(find.text('Home')).height;
        for (final label in ['Attendance', 'Students', 'Timetable']) {
          expect(tester.getSize(find.text(label)).height, lineHeight);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('On a tall screen Quick Actions sit above the navigation bar', (
    tester,
  ) async {
    setScreen(tester, const Size(800, 1280));
    await pumpApp(tester, FakeAuthService.signedIn());
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.maxScrollExtent, 0);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    final navTop = tester
        .getTopLeft(find.byWidget(scaffold.bottomNavigationBar!))
        .dy;
    final actionsBottom = tester
        .getBottomLeft(find.byType(QuickActionsGrid))
        .dy;
    // Only the section's own bottom margin separates them.
    expect(navTop - actionsBottom, moreOrLessEquals(AppSpacing.section));
  });
}
