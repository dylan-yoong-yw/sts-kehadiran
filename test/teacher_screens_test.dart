import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_auth_service.dart';
import 'fakes/fake_class_service.dart';
import 'helpers/test_app.dart';

import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/data/mock_schedule.dart';
import 'package:sts_kehadiran/screens/shared/profile_screen.dart';
import 'package:sts_kehadiran/screens/teacher/attendance_screen.dart';
import 'package:sts_kehadiran/screens/teacher/students_screen.dart';
import 'package:sts_kehadiran/screens/teacher/teacher_shell.dart';
import 'package:sts_kehadiran/screens/teacher/timetable_screen.dart';
import 'package:sts_kehadiran/screens/shared/contact_parents_screen.dart';
import 'package:sts_kehadiran/screens/teacher/monthly_summary_screen.dart';

const _tabs = ['Home', 'Attendance', 'Students', 'Timetable', 'Profile'];

void _expectNavigation(WidgetTester tester, String selectedTab) {
  // A single Scaffold owns the navigation on every tab.
  final shell = find.byType(Scaffold).first;
  final scaffold = tester.widget<Scaffold>(shell);
  expect(scaffold.bottomNavigationBar, isNotNull);
  final navigation = find.byWidget(scaffold.bottomNavigationBar!);
  final bar = tester.widget<NavigationBar>(
    find.descendant(of: navigation, matching: find.byType(NavigationBar)),
  );
  expect(bar.selectedIndex, _tabs.indexOf(selectedTab));
  for (final tab in _tabs) {
    expect(
      find.descendant(of: navigation, matching: find.text(tab)).hitTestable(),
      findsOneWidget,
    );
    final item = find.byTooltip(tab);
    expect(item, findsOneWidget);
    // Icon colours come from the navigation bar theme.
    final icon = find.descendant(of: item, matching: find.byType(Icon));
    expect(
      IconTheme.of(tester.element(icon)).color,
      tab == selectedTab ? AppColors.navy : AppColors.navUnselected,
    );
    // Large enough to tap comfortably.
    final size = tester.getSize(item);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  }
}

class _NavigationObserver extends NavigatorObserver {
  int pushes = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes++;
    super.didPush(route, previousRoute);
  }
}

void main() {
  for (final destination in {
    'Attendance': AttendanceScreen,
    'Students': StudentsScreen,
  }.entries) {
    testWidgets('${destination.key} opens and returns Home', (tester) async {
      await pumpApp(tester, FakeAuthService.signedIn());
      _expectNavigation(tester, 'Home');
      await tester.tap(find.byTooltip(destination.key));
      await tester.pumpAndSettle();
      expect(find.byType(destination.value), findsOneWidget);
      final screen = find.byType(destination.value);
      if (destination.key == 'Attendance') {
        expect(
          find.descendant(of: screen, matching: find.text('Attendance')),
          findsOneWidget,
        );
        expect(find.text('Attendance is under development.'), findsNothing);
      } else {
        expect(
          find.descendant(of: screen, matching: find.text('Students')),
          findsOneWidget,
        );
        expect(find.text('Students is under development.'), findsNothing);
      }
      expect(find.text('Hello, Mr. Leong'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      _expectNavigation(tester, destination.key);

      await tester.tap(find.byTooltip('Home'));
      await tester.pumpAndSettle();
      expect(find.text('STS Kehadiran'), findsOneWidget);
      expect(find.text('Hello, Mr. Leong'), findsOneWidget);
      expect(find.text('Today’s Attendance'), findsOneWidget);
      expect(find.text('Today’s Schedule'), findsOneWidget);
      expect(find.text('Take Attendance'), findsOneWidget);
      expect(find.textContaining('is under development.'), findsNothing);
      _expectNavigation(tester, 'Home');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Timetable shows the day picker and switches days', (
    tester,
  ) async {
    // A Tuesday at 9:20, during the second sample lesson.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: TimetableScreen(
            service: MockTimetableService(),
            teacherId: 'test-user',
            now: () => DateTime(2026, 12, 8, 9, 20),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('8 December 2026'), findsOneWidget);
    expect(find.text('Happening Now'), findsOneWidget);
    expect(find.text('Today’s Schedule'), findsOneWidget);
    expect(find.text('Timetable is under development.'), findsNothing);

    await tester.tap(find.byKey(const Key('timetable-day-4')));
    await tester.pumpAndSettle();
    expect(find.text('10 December 2026'), findsOneWidget);
    expect(find.text('Thursday’s Schedule'), findsOneWidget);
    expect(find.text('First Class'), findsOneWidget);

    await tester.tap(find.byKey(const Key('edit-timetable')));
    await tester.pumpAndSettle();
    expect(find.text('Edit Timetable'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profile shows the signed-in teacher and returns Home', (
    tester,
  ) async {
    await pumpApp(tester, FakeAuthService.signedIn());
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    final screen = find.byType(ProfileScreen);
    expect(screen, findsOneWidget);
    for (final text in ['My Profile', 'Mr. Leong', 'Homeroom teacher of:']) {
      expect(
        find.descendant(of: screen, matching: find.text(text)),
        findsOneWidget,
      );
    }
    expect(find.text('Profile is under development.'), findsNothing);
    _expectNavigation(tester, 'Profile');

    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Mr. Leong'), findsOneWidget);
    _expectNavigation(tester, 'Home');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Switching and reselecting tabs preserves Home without routes', (
    tester,
  ) async {
    // Force scrolling so this verifies a real offset survives tab switches.
    tester.view.physicalSize = const Size(320, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final observer = _NavigationObserver();
    await tester.pumpWidget(
      withProfile(
        classes: FakeClassService(),
        MaterialApp(
          theme: AppTheme.light(),
          navigatorObservers: [observer],
          home: const TeacherShell(teacherName: 'Mr. Leong'),
        ),
      ),
    );
    final initialPushes = observer.pushes;
    await tester.drag(
      find.byKey(const Key('dashboard-scroll')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    final homeScroll = tester.state<ScrollableState>(find.byType(Scrollable));
    final scrollOffset = homeScroll.position.pixels;
    expect(scrollOffset, greaterThan(0));

    for (final tab in [
      'Profile',
      'Attendance',
      'Attendance',
      'Timetable',
      'Students',
      'Home',
      'Home',
    ]) {
      await tester.tap(find.byTooltip(tab));
      await tester.pumpAndSettle();
      _expectNavigation(tester, tab);
      expect(observer.pushes, initialPushes);
      expect(
        Navigator.of(tester.element(find.byType(TeacherShell))).canPop(),
        isFalse,
      );
      if (tab == 'Profile') {
        expect(find.text('My Profile'), findsOneWidget);
        expect(find.textContaining('is under development.'), findsNothing);
      } else if (tab == 'Attendance') {
        expect(find.byType(AttendanceScreen), findsOneWidget);
        expect(find.textContaining('is under development.'), findsNothing);
      } else if (tab == 'Timetable') {
        expect(find.byType(TimetableScreen), findsOneWidget);
        expect(find.textContaining('is under development.'), findsNothing);
      } else if (tab == 'Students') {
        expect(find.byType(StudentsScreen), findsOneWidget);
        expect(find.text('Students is under development.'), findsNothing);
      }
    }

    expect(find.text('Hello, Mr. Leong'), findsOneWidget);
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable)),
      same(homeScroll),
    );
    expect(homeScroll.position.pixels, scrollOffset);
    expect(tester.takeException(), isNull);
  });

  testWidgets('View Reports opens Monthly AI Summary and returns', (
    tester,
  ) async {
    await pumpApp(tester, FakeAuthService.signedIn());
    await tester.scrollUntilVisible(
      find.text('View Reports'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('View Reports'));
    await tester.pumpAndSettle();
    expect(find.byType(MonthlySummaryScreen), findsOneWidget);
    expect(find.text('Monthly AI Summary'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(MonthlySummaryScreen), findsNothing);
    expect(find.text('View Reports').hitTestable(), findsOneWidget);
  });

  testWidgets('Contact Parents opens the directory and returns', (
    tester,
  ) async {
    await pumpApp(tester, FakeAuthService.signedIn());
    await tester.scrollUntilVisible(
      find.text('Contact Parents'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Contact Parents'));
    await tester.pumpAndSettle();
    expect(find.byType(ContactParentsScreen), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(ContactParentsScreen), findsNothing);
    expect(find.text('Contact Parents').hitTestable(), findsOneWidget);
  });

  testWidgets('Manage Classes opens the Students tab', (tester) async {
    await pumpApp(tester, FakeAuthService.signedIn());
    await tester.scrollUntilVisible(
      find.text('Manage Classes'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Manage Classes'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentsScreen).hitTestable(), findsOneWidget);
  });
}
