import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/screens/admin/register_screen.dart';
import 'package:sts_kehadiran/widgets/attendance_widgets.dart';

import 'fakes/fake_attendance_service.dart';
import 'fakes/fake_class_service.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

Future<void> _pump(
  WidgetTester tester, {
  FakeAttendanceService? attendance,
  FakeClassService? classes,
  AttendanceRegister? register,
}) async {
  await tester.pumpWidget(
    adminScreenApp(
      RegisterScreen(
        register: register ?? bijakRegister,
        adminUid: testAdminUid,
      ),
      attendance:
          attendance ?? fakeAttendance(register == null ? null : [register]),
      classes: classes ?? fakeClasses(),
    ),
  );
  await tester.pump();
}

Future<void> _chooseFilter(WidgetTester tester, String label) async {
  final filter = find.byKey(const Key('register-filter'));
  await tester.scrollUntilVisible(
    filter,
    100,
    scrollable: find.descendant(
      of: find.byKey(const Key('register-scroll')),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.tap(filter);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

/// The names listed, in order.
List<String> _listedNames(WidgetTester tester) =>
    [
      for (final s in testStudents)
        if (find.text(s.name).evaluate().isNotEmpty) s.name,
    ]..sort(
      (a, b) => tester
          .getTopLeft(find.text(a))
          .dy
          .compareTo(tester.getTopLeft(find.text(b)).dy),
    );

Future<void> _confirmDialog(WidgetTester tester, String action) async {
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, action),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadTestFont);

  testWidgets('shows the class, date and counts', (tester) async {
    await _pump(tester);
    expect(find.text('Attendance'), findsOneWidget);
    expect(find.text('5 Bijak'), findsOneWidget);
    expect(find.text('Wednesday, 21 October 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('Present: 3'), findsOneWidget);
    expect(find.bySemanticsLabel('Absent: 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Late: 1'), findsOneWidget);
    // Each count has a word and an icon, not only a colour.
    for (final mark in AttendanceStatus.values) {
      final card = find.byKey(Key('count-${mark.name}'));
      expect(
        find.descendant(of: card, matching: find.text(mark.label)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.byType(Icon)),
        findsOneWidget,
      );
    }
  });

  testWidgets('lists absent students by default, with their mark', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Absent students (1)'), findsOneWidget);
    expect(_listedNames(tester), ['Tan Mei Ling']);
    expect(
      find.widgetWithText(AttendanceStatusLabel, 'Absent'),
      findsOneWidget,
    );
  });

  testWidgets('the filter shows late, present or all students by name', (
    tester,
  ) async {
    await _pump(tester);
    await _chooseFilter(tester, 'Late');
    expect(find.text('Late students (1)'), findsOneWidget);
    expect(_listedNames(tester), ['Muhammad Hafiz bin Abdullah']);

    await _chooseFilter(tester, 'Present');
    expect(find.text('Present students (3)'), findsOneWidget);
    expect(_listedNames(tester), ['Alvin Jong', 'Ivy Tiong', 'Rachel Chai']);

    await _chooseFilter(tester, 'All');
    expect(find.text('All students (5)'), findsOneWidget);
    expect(_listedNames(tester), [
      'Alvin Jong',
      'Ivy Tiong',
      'Muhammad Hafiz bin Abdullah',
      'Rachel Chai',
      'Tan Mei Ling',
    ]);
  });

  testWidgets('a student row reads name and mark together', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(
      tester.getSemantics(find.text('Tan Mei Ling')),
      matchesSemantics(label: 'Tan Mei Ling\nAbsent'),
    );
    semantics.dispose();
  });

  testWidgets('says when no student matches the filter', (tester) async {
    await _pump(
      tester,
      register: testRegister(
        '5-bijak',
        entries: const {'s3': AttendanceStatus.present},
      ),
    );
    expect(find.text('Absent students (0)'), findsOneWidget);
    expect(find.text('No absent students.'), findsOneWidget);
  });

  testWidgets('a student missing from the class list is still shown', (
    tester,
  ) async {
    await _pump(
      tester,
      register: testRegister(
        '5-bijak',
        entries: const {'gone': AttendanceStatus.absent},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Unknown student'), findsOneWidget);
  });

  group('transferred students (FR-09)', () {
    /// Tan Mei Ling, absent in 5 Bijak's register, now in [classId].
    Student meiLingIn(String classId) =>
        Student(id: 's2', name: 'Tan Mei Ling', classId: classId);

    testWidgets('are named, with their new class', (tester) async {
      final classes = fakeClasses()..putStudent(meiLingIn('5-mesra'));
      await _pump(tester, classes: classes);
      await tester.pumpAndSettle();
      expect(find.text('Absent students (1)'), findsOneWidget);
      expect(
        find.text('Tan Mei Ling (transferred to 5 Mesra)'),
        findsOneWidget,
      );
      expect(find.text('Unknown student'), findsNothing);

      // Everyone else is listed as before.
      await _chooseFilter(tester, 'All');
      expect(_listedNames(tester), [
        'Alvin Jong',
        'Ivy Tiong',
        'Muhammad Hafiz bin Abdullah',
        'Rachel Chai',
      ]);
    });

    testWidgets('a transfer made while the screen is open shows', (
      tester,
    ) async {
      final classes = fakeClasses();
      await _pump(tester, classes: classes);
      expect(find.text('Tan Mei Ling'), findsOneWidget);

      classes.putStudent(meiLingIn('5-mesra'));
      await tester.pumpAndSettle();
      expect(
        find.text('Tan Mei Ling (transferred to 5 Mesra)'),
        findsOneWidget,
      );

      // And back again.
      classes.putStudent(meiLingIn('5-bijak'));
      await tester.pumpAndSettle();
      expect(find.text('Tan Mei Ling'), findsOneWidget);
    });

    testWidgets('a class that cannot be found is left out', (tester) async {
      final classes = fakeClasses()..putStudent(meiLingIn('no-such-class'));
      await _pump(tester, classes: classes);
      await tester.pumpAndSettle();
      expect(find.text('Tan Mei Ling (transferred)'), findsOneWidget);
    });

    testWidgets('the other names do not wait for the lookup, or need it', (
      tester,
    ) async {
      final classes = fakeClasses()
        ..putStudent(meiLingIn('5-mesra'))
        ..findGate = Completer()
        ..findError = 'offline';
      await _pump(tester, classes: classes);
      expect(find.text('Loading name…'), findsOneWidget);
      await _chooseFilter(tester, 'All');
      expect(find.text('Alvin Jong'), findsOneWidget);

      classes.findGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Unknown student'), findsOneWidget);
      expect(find.text('Alvin Jong'), findsOneWidget);
    });

    testWidgets('a long name fits at 360x640 with text x2', (tester) async {
      setScreen(tester, const Size(360, 640), textScale: 2);
      final classes = fakeClasses()
        ..putStudent(
          const Student(
            id: 's2',
            name: 'Muhammad Hafizuddin bin Abdul Rahman',
            classId: '5-mesra',
          ),
        );
      await _pump(tester, classes: classes);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('(transferred to 5 Mesra)'),
        100,
        scrollable: find.descendant(
          of: find.byKey(const Key('register-scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('shows loading and error states for the names', (tester) async {
    final classes = fakeClasses()..loading = true;
    await _pump(tester, classes: classes);
    expect(find.bySemanticsLabel('Loading students'), findsOneWidget);
    // The counts do not wait for the names.
    expect(find.bySemanticsLabel('Absent: 1'), findsOneWidget);

    classes
      ..loading = false
      ..watchError = 'offline';
    // Open the screen again, so it asks for a new stream.
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, classes: classes);
    expect(find.text('Couldn’t load the students’ names.'), findsOneWidget);

    classes.watchError = null;
    await tester.tap(find.widgetWithText(TextButton, 'Try again'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Tan Mei Ling'), findsOneWidget);
  });

  testWidgets('says when the register no longer exists', (tester) async {
    await _pump(tester, attendance: fakeAttendance(const []));
    expect(find.text('This register is no longer available.'), findsOneWidget);
    expect(find.byKey(const Key('register-done')), findsNothing);
  });

  testWidgets('Done asks first; cancelling changes nothing', (tester) async {
    final attendance = fakeAttendance();
    await _pump(tester, attendance: attendance);
    expect(
      find.text('Click ‘Done’ once keyed into the school system'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('register-done')));
    await tester.pumpAndSettle();
    expect(find.text('Mark as processed?'), findsOneWidget);
    expect(
      find.textContaining('5 Bijak’s register for 21 October 2026'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(attendance.processed, isEmpty);
    expect(attendance[bijakRegister.id]!.isProcessed, isFalse);
  });

  testWidgets('Done marks the register processed by this admin', (
    tester,
  ) async {
    final attendance = fakeAttendance();
    await _pump(tester, attendance: attendance);
    await tester.tap(find.byKey(const Key('register-done')));
    await tester.pumpAndSettle();
    await _confirmDialog(tester, 'Done');

    expect(attendance.processed, [(bijakRegister.id, testAdminUid)]);
    final saved = attendance[bijakRegister.id]!;
    expect(saved.status, RegisterStatus.processed);
    expect(saved.processedBy, testAdminUid);
    expect(find.text('Processed on 21 Oct 2026, 10:00 AM'), findsOneWidget);
    expect(find.byKey(const Key('register-done')), findsNothing);
    expect(find.byKey(const Key('register-undo')), findsOneWidget);
  });

  testWidgets('Undo asks first, then returns the register to submitted', (
    tester,
  ) async {
    final processed = testRegister(
      '5-bijak',
      entries: bijakRegister.entries,
      processed: true,
    );
    final attendance = fakeAttendance([processed]);
    await _pump(tester, attendance: attendance, register: processed);
    expect(find.text('Processed on 21 Oct 2026, 9:42 AM'), findsOneWidget);

    await tester.tap(find.byKey(const Key('register-undo')));
    await tester.pumpAndSettle();
    expect(find.text('Undo processing?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(attendance.unprocessed, isEmpty);

    await tester.tap(find.byKey(const Key('register-undo')));
    await tester.pumpAndSettle();
    await _confirmDialog(tester, 'Undo');
    expect(attendance.unprocessed, [processed.id]);
    expect(attendance[processed.id]!.status, RegisterStatus.submitted);
    expect(attendance[processed.id]!.processedBy, isNull);
    expect(find.byKey(const Key('processed-on')), findsNothing);
    expect(find.byKey(const Key('register-done')), findsOneWidget);
  });

  testWidgets('Done is disabled while saving', (tester) async {
    final attendance = fakeAttendance()..writeGate = Completer();
    await _pump(tester, attendance: attendance);
    await tester.tap(find.byKey(const Key('register-done')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Done').last);
    await tester.pump();

    final done = tester.widget<FilledButton>(
      find.byKey(const Key('register-done')),
    );
    expect(done.onPressed, isNull);
    expect(find.bySemanticsLabel('Saving'), findsOneWidget);

    attendance.writeGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('register-undo')), findsOneWidget);
  });

  testWidgets('a failed save says so and leaves Done available', (
    tester,
  ) async {
    final attendance = fakeAttendance()..writeError = 'permission-denied';
    await _pump(tester, attendance: attendance);
    await tester.tap(find.byKey(const Key('register-done')));
    await tester.pumpAndSettle();
    await _confirmDialog(tester, 'Done');
    expect(
      find.text('Couldn’t save. Check your connection and try again.'),
      findsOneWidget,
    );
    final done = tester.widget<FilledButton>(
      find.byKey(const Key('register-done')),
    );
    expect(done.onPressed, isNotNull);
  });

  testWidgets('follows changes made elsewhere', (tester) async {
    final attendance = fakeAttendance();
    await _pump(tester, attendance: attendance);
    attendance.put(bijakRegister.markedProcessed(by: 'other-admin', at: null));
    await tester.pump();
    // Processed elsewhere, waiting for the server's time.
    expect(find.text('Processed just now'), findsOneWidget);
  });

  testWidgets('buttons and the filter meet the 48 dp target', (tester) async {
    await _pump(tester);
    for (final key in ['register-done', 'register-filter']) {
      expect(
        tester.getSize(find.byKey(Key(key))).height,
        greaterThanOrEqualTo(48),
        reason: key,
      );
    }
    expect(
      tester.getSize(find.byKey(const Key('register-done'))).width,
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
        await _chooseFilter(tester, 'All');
        await tester.drag(
          find.byKey(const Key('register-scroll')),
          const Offset(0, -4000),
        );
        await tester.pumpAndSettle();
        expect(find.text('Tan Mei Ling').hitTestable(), findsOneWidget);
        expect(
          find.byKey(const Key('register-done')).hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
