import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/screens/admin/register_screen.dart';
import 'package:sts_kehadiran/screens/admin/submissions_screen.dart';

import 'fakes/fake_attendance_service.dart';
import 'fakes/fake_class_service.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

/// The day in design 9_attendanceAdmin2: two to key in, one processed,
/// 5 Setia missing and 1 Amanah without a teacher.
List<AttendanceRegister> _registers() => [
  testRegister('5-jujur', hour: 7, minute: 18, processed: true),
  testRegister('5-mesra', hour: 7, minute: 19),
  bijakRegister,
];

Future<void> _pump(
  WidgetTester tester, {
  FakeAttendanceService? attendance,
  FakeClassService? classes,
}) async {
  await tester.pumpWidget(
    adminScreenApp(
      SubmissionsScreen(adminUid: testAdminUid, now: () => testNow),
      attendance: attendance ?? fakeAttendance(_registers()),
      classes: classes ?? fakeClasses(),
    ),
  );
  await tester.pump();
}

Finder _tile(String registerId) => find.byKey(Key('register-$registerId'));

String _id(String classId) => AttendanceRegister.idFor(classId, testDay);

Future<void> _scrollTo(WidgetTester tester, Finder finder) =>
    tester.scrollUntilVisible(
      finder,
      100,
      scrollable: find.descendant(
        of: find.byKey(const Key('submissions-scroll')),
        matching: find.byType(Scrollable),
      ),
    );

void main() {
  setUpAll(loadTestFont);

  testWidgets('shows today with its date', (tester) async {
    await _pump(tester);
    expect(find.text('Attendance'), findsOneWidget);
    expect(find.text('Today’s submission'), findsOneWidget);
    expect(find.text('21 October 2026'), findsOneWidget);
    expect(find.byKey(const Key('back-to-today')), findsNothing);
  });

  testWidgets('lists registers to key in first, each with its time', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Submitted (3)'), findsOneWidget);
    final order = [
      _id('5-bijak'),
      _id('5-mesra'),
      _id('5-jujur'),
    ].map((id) => tester.getTopLeft(_tile(id)).dy).toList();
    expect(order, [...order]..sort());
    expect(
      find.descendant(
        of: _tile(_id('5-bijak')),
        matching: find.text('Submitted 7:28 AM'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _tile(_id('5-mesra')),
        matching: find.text('Submitted 7:19 AM'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('processed registers are greyed and labelled', (tester) async {
    await _pump(tester);
    Card card(String classId) => tester.widget<Card>(
      find.descendant(of: _tile(_id(classId)), matching: find.byType(Card)),
    );
    expect(card('5-jujur').color, AppColors.processedSurface);
    expect(card('5-bijak').color, Colors.white);
    // Said in words too, not only by colour.
    expect(
      find.descendant(
        of: _tile(_id('5-jujur')),
        matching: find.text('Processed'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _tile(_id('5-bijak')),
        matching: find.text('Processed'),
      ),
      findsNothing,
    );
  });

  testWidgets('a register reads as one button', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(
      tester.getSemantics(find.text('5 Jujur')),
      matchesSemantics(
        label: '5 Jujur\nSubmitted 7:18 AM\nProcessed',
        isButton: true,
        hasTapAction: true,
        hasFocusAction: true,
        isFocusable: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('lists assigned classes with no register', (tester) async {
    await _pump(tester);
    await _scrollTo(tester, find.text('Not yet submitted (1)'));
    expect(find.byKey(const Key('missing-5-setia')), findsOneWidget);
    expect(find.text('Not submitted'), findsOneWidget);
    // 1 Amanah has no teacher, so no register is expected.
    expect(find.byKey(const Key('missing-1-amanah')), findsNothing);
  });

  testWidgets('a new register appears as it arrives', (tester) async {
    final attendance = fakeAttendance(_registers());
    await _pump(tester, attendance: attendance);
    attendance.put(testRegister('5-setia', hour: 7, minute: 40));
    await tester.pump();
    expect(find.text('Submitted (4)'), findsOneWidget);
    expect(_tile(_id('5-setia')), findsOneWidget);
    await _scrollTo(tester, find.text('Not yet submitted (0)'));
    expect(find.byKey(const Key('missing-5-setia')), findsNothing);
    expect(find.text('Every class has submitted.'), findsOneWidget);
  });

  testWidgets('a register processed elsewhere moves down and greys', (
    tester,
  ) async {
    final attendance = fakeAttendance(_registers());
    await _pump(tester, attendance: attendance);
    attendance.put(bijakRegister.markedProcessed(by: 'other', at: testNow));
    await tester.pump();
    expect(
      tester.getTopLeft(_tile(_id('5-mesra'))).dy,
      lessThan(tester.getTopLeft(_tile(_id('5-bijak'))).dy),
    );
    expect(
      find.descendant(
        of: _tile(_id('5-bijak')),
        matching: find.text('Processed'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows a spinner while loading', (tester) async {
    final attendance = fakeAttendance(_registers())..loading = true;
    await _pump(tester, attendance: attendance);
    expect(find.bySemanticsLabel('Loading submissions'), findsOneWidget);
    expect(find.text('Submitted (3)'), findsNothing);
  });

  testWidgets('shows an error with a working retry', (tester) async {
    final attendance = fakeAttendance(_registers())..watchError = 'offline';
    await _pump(tester, attendance: attendance);
    expect(find.text('Couldn’t load submissions.'), findsOneWidget);

    attendance.watchError = null;
    final retry = find.widgetWithText(TextButton, 'Try again');
    expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
    await tester.tap(retry);
    await tester.pump();
    await tester.pump();
    expect(find.text('Couldn’t load submissions.'), findsNothing);
    expect(find.text('Submitted (3)'), findsOneWidget);
  });

  testWidgets('says when nothing has been submitted', (tester) async {
    await _pump(tester, attendance: fakeAttendance(const []));
    expect(find.text('Submitted (0)'), findsOneWidget);
    expect(
      find.text('No registers submitted for this day yet.'),
      findsOneWidget,
    );
    await _scrollTo(tester, find.text('Not yet submitted (4)'));
  });

  testWidgets('says when no class has a teacher', (tester) async {
    await _pump(
      tester,
      attendance: fakeAttendance(const []),
      classes: FakeClassService(),
    );
    await _scrollTo(
      tester,
      find.text('No classes have a teacher assigned yet.'),
    );
  });

  testWidgets('another day can be chosen, then today again', (tester) async {
    final attendance = fakeAttendance([
      ..._registers(),
      testRegister('5-setia', date: DateTime(2026, 10, 20), processed: true),
    ]);
    await _pump(tester, attendance: attendance);
    await tester.tap(find.byKey(const Key('pick-date')));
    await tester.pumpAndSettle();
    expect(find.text('Choose a day'), findsOneWidget);
    await tester.tap(find.text('20'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(attendance.requestedDays.last, '2026-10-20');
    expect(find.text('Submissions'), findsOneWidget);
    expect(find.text('20 October 2026'), findsOneWidget);
    expect(find.text('Submitted (1)'), findsOneWidget);
    expect(
      _tile(AttendanceRegister.idFor('5-setia', DateTime(2026, 10, 20))),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('back-to-today')));
    await tester.pumpAndSettle();
    expect(attendance.requestedDays.last, '2026-10-21');
    expect(find.text('Today’s submission'), findsOneWidget);
    expect(find.text('Submitted (3)'), findsOneWidget);
  });

  testWidgets('days after today cannot be chosen', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('pick-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('22'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('21 October 2026'), findsOneWidget);
  });

  testWidgets('ends with "Not yet submitted": no report buttons or '
      'coming-soon note', (tester) async {
    await _pump(tester);
    await _scrollTo(tester, find.byKey(const Key('missing-5-setia')));
    for (final gone in [
      find.byKey(const Key('monthly-report'), skipOffstage: false),
      find.byKey(const Key('summary'), skipOffstage: false),
      find.text('Generate Monthly Report', skipOffstage: false),
      find.text('Generate Summary', skipOffstage: false),
      find.textContaining('Coming soon', skipOffstage: false),
    ]) {
      expect(gone, findsNothing);
    }
    // The page's last item is the last class not yet submitted.
    final list = tester.widget<ListView>(
      find.byKey(const Key('submissions-scroll')),
    );
    final items = (list.childrenDelegate as SliverChildListDelegate).children;
    expect(items.last.key, const Key('missing-5-setia'));
  });

  testWidgets('a register opens its details, and back returns', (tester) async {
    await _pump(tester);
    await tester.tap(_tile(_id('5-bijak')));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.text('Absent students (1)'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsNothing);
    expect(find.text('Today’s submission'), findsOneWidget);
  });

  testWidgets('Done on the details is reflected in the list', (tester) async {
    final attendance = fakeAttendance(_registers());
    await _pump(tester, attendance: attendance);
    await tester.tap(_tile(_id('5-bijak')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('register-done')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Done').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(attendance.processed.single, (_id('5-bijak'), testAdminUid));
    expect(
      find.descendant(
        of: _tile(_id('5-bijak')),
        matching: find.text('Processed'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('meets tap target, label and contrast guidelines', (
    tester,
  ) async {
    await _pump(tester);
    for (final id in ['5-bijak', '5-jujur']) {
      expect(tester.getSize(_tile(_id(id))).height, greaterThanOrEqualTo(48));
    }
    expect(
      tester.getSize(find.byKey(const Key('pick-date'))).height,
      greaterThanOrEqualTo(48),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });

  for (final size in phoneSizes) {
    for (final scale in textScales) {
      testWidgets('no overflow at $size, text x$scale', (tester) async {
        setScreen(tester, size, textScale: scale);
        await _pump(tester);
        expect(_tile(_id('5-bijak')), findsOneWidget);
        // "Processed" stays on one line instead of breaking mid-word.
        final processed = find.text('Processed');
        await _scrollTo(tester, processed);
        final style = tester.widget<Text>(processed).style!;
        expect(
          tester.getSize(processed).height,
          lessThan(style.fontSize! * style.height! * scale * 1.5),
        );
        // The end of the page.
        await _scrollTo(tester, find.byKey(const Key('missing-5-setia')));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
