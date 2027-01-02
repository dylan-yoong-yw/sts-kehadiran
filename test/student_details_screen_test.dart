import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/screens/shared/student_details_screen.dart';
import 'package:sts_kehadiran/services/register_service.dart';
import 'package:sts_kehadiran/services/save_result.dart';
import 'package:sts_kehadiran/widgets/attendance_widgets.dart';
import 'package:sts_kehadiran/widgets/student_form_dialog.dart';

import 'fakes/fake_class_service.dart';
import 'fakes/fake_register_service.dart';
import 'fakes/fake_student_service.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

const _aisyah = Student(
  id: 's1',
  name: 'Aisyah binti Kamal',
  classId: '5-bijak',
  guardianName: 'Kamal bin Yusof',
  guardianPhone: '+60120000101',
);

const _p = AttendanceStatus.present;
const _l = AttendanceStatus.late;
const _a = AttendanceStatus.absent;

/// Registers of 5 Bijak marking student s1 on each of [marks]' days.
FakeRegisterService _registers([
  Map<DateTime, AttendanceStatus> marks = const {},
]) => FakeRegisterService(
  attendance: fakeAttendance([
    for (final MapEntry(key: date, value: mark) in marks.entries)
      testRegister('5-bijak', date: date, entries: {'s1': mark, 's2': _p}),
  ]),
  classes: FakeClassService(),
  currentUid: () => 'ali',
);

/// October 2026, the month of [testNow]: 18 present, 1 late and 2 absent,
/// which is 19 of 21 days attended.
final _october = {
  for (final (i, day) in [
    for (var d = 1; d <= 29; d++)
      if (DateTime(2026, 10, d).weekday <= DateTime.friday) d,
  ].indexed)
    DateTime(2026, 10, day): i < 18 ? _p : (i == 18 ? _l : _a),
};

typedef _OnEdit = Future<SaveResult> Function(StudentFormValues values);

/// [student]'s details, opened from a first page so it has a back button.
/// The clock is [testNow], in October 2026.
Future<void> _pump(
  WidgetTester tester, {
  Student student = _aisyah,
  _OnEdit? onEdit,
  FakeRegisterService? registers,
  AppThemeMode mode = AppThemeMode.light,
}) async {
  final theme = AppTheme.forMode(mode);
  addTearDown(() => AppTheme.forMode(AppThemeMode.light));
  final app = MaterialApp(
    theme: theme,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => StudentDetailsScreen(
                  student: student,
                  className: '5 Bijak',
                  onEdit: onEdit ?? (_) async => SaveResult.sent,
                  now: () => testNow,
                ),
              ),
            ),
            child: const Text('First page'),
          ),
        ),
      ),
    ),
  );
  await tester.pumpWidget(
    registers == null
        ? app
        : Provider<RegisterService>.value(value: registers, child: app),
  );
  await tester.tap(find.text('First page'));
  // Not pumpAndSettle: the loading spinner never settles.
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('More options'));
  await tester.pumpAndSettle();
}

Future<void> _openForm(WidgetTester tester) async {
  await _openMenu(tester);
  await tester.tap(find.text('Edit'));
  await tester.pumpAndSettle();
  expect(find.text('Edit student'), findsOneWidget);
}

final _nameField = find.byKey(const Key('student-form-name'));
final _guardianField = find.byKey(const Key('student-form-guardian'));
final _phoneField = find.byKey(const Key('student-form-phone'));

final _next = find.byTooltip('Next month');
final _previous = find.byTooltip('Previous month');

String _month(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('student-month'))).data!;

bool _enabled(WidgetTester tester, Finder tooltip) =>
    tester
        .widget<IconButton>(
          find.ancestor(of: tooltip, matching: find.byType(IconButton)),
        )
        .onPressed !=
    null;

Finder _count(AttendanceStatus status, int count) => find.descendant(
  of: find.byKey(Key('count-${status.name}')),
  matching: find.text('$count'),
);

Finder _rate(String text) => find.descendant(
  of: find.byKey(const Key('attendance-rate')),
  matching: find.text(text, findRichText: true),
);

/// A text showing exactly [text] on screen. Unlike [find.text], ignores
/// what screen readers say instead (the phone number's digits).
Finder _shown(String text) => find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      (widget.data ??
              widget.textSpan?.toPlainText(includeSemanticsLabels: false)) ==
          text,
  description: 'text shown as "$text"',
);

void main() {
  setUpAll(loadTestFont);

  testWidgets('shows name, class and emergency contact', (tester) async {
    await _pump(tester);
    expect(find.text('Student Details'), findsOneWidget);
    expect(find.text('Aisyah binti Kamal'), findsOneWidget);
    expect(find.text('5 Bijak'), findsOneWidget);
    expect(find.text('Emergency contact'), findsOneWidget);
    expect(find.text('Kamal bin Yusof'), findsOneWidget);
    expect(_shown('+60 12-000 0101'), findsOneWidget);
    // The first and last words' initials, in place of a photo.
    expect(find.text('AK'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Additional Information'), findsNothing);
  });

  testWidgets('an archived student is tagged as archived', (tester) async {
    await _pump(
      tester,
      student: const Student(
        id: 's2',
        name: 'Bella Tiong',
        classId: '5-bijak',
        status: StudentStatus.archived,
      ),
    );
    expect(find.text('Archived'), findsOneWidget);
    expect(find.text('Active'), findsNothing);
  });

  testWidgets('a graduate is tagged as a past student', (tester) async {
    await _pump(
      tester,
      student: const Student(
        id: 's2',
        name: 'Bella Tiong',
        classId: '5-bijak',
        status: StudentStatus.pastStudent,
      ),
    );
    expect(find.text('Past student'), findsOneWidget);
    expect(find.text('Active'), findsNothing);
  });

  testWidgets('says "Not recorded" for a blank guardian name or phone', (
    tester,
  ) async {
    await _pump(
      tester,
      student: const Student(
        id: 's2',
        name: 'Bella Tiong',
        classId: '5-bijak',
        guardianName: '  ',
      ),
    );
    expect(find.text('Not recorded'), findsNWidgets(2));
    // Nothing to copy.
    expect(find.byKey(const Key('copy-phone')), findsNothing);
  });

  testWidgets('Copy copies the phone number as stored', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _pump(tester);
    await tester.tap(find.byTooltip('Copy phone number'));
    await tester.pump();
    expect(copied, '+60120000101');
    expect(find.text('Emergency phone copied.'), findsOneWidget);
  });

  testWidgets('the only action is Edit, in the menu: no archive, transfer or '
      'delete', (tester) async {
    await _pump(tester);
    expect(
      tester
          .widgetList<IconButton>(find.byType(IconButton))
          .map((button) => button.tooltip),
      unorderedEquals([
        'Back',
        'More options',
        'Copy phone number',
        'Previous month',
        'Next month',
      ]),
    );
    await _openMenu(tester);
    expect(find.byType(PopupMenuItem<void>), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    for (final action in ['Archive', 'Transfer', 'Delete']) {
      expect(find.textContaining(action), findsNothing, reason: action);
    }
  });

  group('edit', () {
    /// Each role saves through its own service, as their screens do.
    _OnEdit saver(String role, FakeClassService classes) {
      if (role == 'admin') {
        final admin = fakeSchoolAdmin(classes);
        return (v) => admin.updateStudent(
          's1',
          name: v.name,
          guardianName: v.guardianName,
          guardianPhone: v.guardianPhone,
        );
      }
      final teacher = FakeStudentService(
        classes: classes,
        currentUid: () => 'ali',
      );
      return (v) => teacher.updateStudent(
        's1',
        name: v.name,
        guardianName: v.guardianName,
        guardianPhone: v.guardianPhone,
      );
    }

    for (final role in ['teacher', 'admin']) {
      testWidgets('the $role’s edit is saved and shows at once', (
        tester,
      ) async {
        final classes = FakeClassService(
          classes: const [
            SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 'ali'),
          ],
          students: const [_aisyah],
        );
        await _pump(tester, onEdit: saver(role, classes));
        await _openForm(tester);
        await tester.enterText(_guardianField, 'Siti Aminah');
        await tester.enterText(_phoneField, '019-876 5432');
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        final saved = classes.student('s1')!;
        expect(saved.guardianName, 'Siti Aminah');
        expect(saved.guardianPhone, '+60198765432');
        expect(saved.updatedBy, role == 'admin' ? testAdminUid : 'ali');
        expect(find.text('Student information saved.'), findsOneWidget);
        expect(find.text('Siti Aminah'), findsOneWidget);
        expect(_shown('+60 19-876 5432'), findsOneWidget);
      });
    }

    testWidgets('offline, says it will send later', (tester) async {
      await _pump(tester, onEdit: (_) async => SaveResult.queued);
      await _openForm(tester);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text("Saved offline - will send when you're back online"),
        findsOneWidget,
      );
      expect(find.text('Student information saved.'), findsNothing);
    });

    testWidgets('a failed save keeps the form open and the page as it was', (
      tester,
    ) async {
      await _pump(tester, onEdit: (_) async => throw Exception('refused'));
      await _openForm(tester);
      await tester.enterText(_guardianField, 'Siti Aminah');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not save student: Exception: refused'),
        findsOneWidget,
      );
      expect(find.text('Edit student'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Kamal bin Yusof'), findsOneWidget);
      expect(find.text('Siti Aminah'), findsNothing);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('the form’s fields are spaced apart and fit at 360x640, '
          'text x$scale', (tester) async {
        setScreen(tester, const Size(360, 640), textScale: scale);
        await _pump(tester);
        await _openForm(tester);
        final name = tester.getRect(_nameField);
        final guardian = tester.getRect(_guardianField);
        final phone = tester.getRect(_phoneField);
        expect(guardian.top - name.bottom, greaterThanOrEqualTo(16));
        expect(phone.top - guardian.bottom, greaterThanOrEqualTo(16));
        // The last field can be reached, by scrolling if need be.
        await tester.ensureVisible(_phoneField);
        await tester.pumpAndSettle();
        expect(_phoneField.hitTestable(), findsOneWidget);
        expect(find.text('Save').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('attendance', () {
    testWidgets('counts present, late and absent apart, late as attended', (
      tester,
    ) async {
      await _pump(tester, registers: _registers(_october));
      expect(_month(tester), 'October 2026');
      expect(_count(_p, 18), findsOneWidget);
      expect(_count(_l, 1), findsOneWidget);
      expect(_count(_a, 2), findsOneWidget);
      expect(_rate('Attendance rate 90% · 21 school days'), findsOneWidget);
    });

    testWidgets('the log shows every marked day, newest first', (tester) async {
      setScreen(tester, const Size(412, 3000));
      await _pump(tester, registers: _registers(_october));
      final log = find.textContaining(RegExp(r'^\w{3}, \d+ Oct$'));
      expect(log, findsNWidgets(21));
      expect(tester.widget<Text>(log.first).data, 'Thu, 29 Oct');
      expect(tester.widget<Text>(log.last).data, 'Thu, 1 Oct');
    });

    testWidgets('leaves out days the student was not marked', (tester) async {
      final registers = _registers({DateTime(2026, 10, 20): _l});
      registers.attendance.put(
        testRegister(
          '5-bijak',
          date: DateTime(2026, 10, 19),
          entries: {'s2': _a},
        ),
      );
      await _pump(tester, registers: registers);
      expect(find.text('Tue, 20 Oct'), findsOneWidget);
      expect(find.text('Mon, 19 Oct'), findsNothing);
      expect(_rate('Attendance rate 100% · 1 school day'), findsOneWidget);
    });

    testWidgets('the arrows change the month, never to a future one', (
      tester,
    ) async {
      await _pump(
        tester,
        registers: _registers({
          DateTime(2026, 9, 30): _a,
          DateTime(2026, 10, 1): _p,
        }),
      );
      expect(_enabled(tester, _next), isFalse);
      await tester.tap(_previous);
      await tester.pumpAndSettle();
      expect(_month(tester), 'September 2026');
      expect(_count(_a, 1), findsOneWidget);
      expect(find.text('Wed, 30 Sep'), findsOneWidget);
      expect(find.text('Thu, 1 Oct'), findsNothing);

      await tester.tap(_next);
      await tester.pumpAndSettle();
      expect(_month(tester), 'October 2026');
      expect(_enabled(tester, _next), isFalse);
    });

    testWidgets('the arrows stand out in the dark', (tester) async {
      await _pump(tester, mode: AppThemeMode.dark, registers: _registers());
      for (final arrow in [_previous, _next]) {
        final button = tester.widget<IconButton>(
          find.ancestor(of: arrow, matching: find.byType(IconButton)),
        );
        expect(button.color, AppPalette.dark.navy);
      }
    });

    testWidgets('goes back to January five years ago', (tester) async {
      await _pump(tester, registers: _registers());
      // October 2026 to January 2021.
      for (var i = 0; i < 5 * 12 + 9; i++) {
        expect(_enabled(tester, _previous), isTrue);
        await tester.tap(_previous);
        await tester.pump();
      }
      expect(_month(tester), 'January 2021');
      expect(_enabled(tester, _previous), isFalse);
    });

    testWidgets('a month with no records says so, with no rate', (
      tester,
    ) async {
      await _pump(tester, registers: _registers());
      expect(
        find.text('No attendance records for this month.'),
        findsOneWidget,
      );
      for (final status in AttendanceStatus.values) {
        expect(_count(status, 0), findsOneWidget);
      }
      expect(find.byKey(const Key('attendance-rate')), findsNothing);
    });

    testWidgets('while a month loads, the last one’s marks are not shown', (
      tester,
    ) async {
      final registers = _registers(_october);
      await _pump(tester, registers: registers);
      registers.loading = true;
      await tester.tap(_previous);
      await tester.pump();
      expect(_month(tester), 'September 2026');
      expect(find.byType(LoadingIndicator), findsOneWidget);
      expect(_count(_p, 18), findsNothing);
      expect(find.text('Recent log'), findsNothing);
    });

    testWidgets('a failed load says so; another month can be tried', (
      tester,
    ) async {
      final registers = _registers(_october)..watchError = Exception('offline');
      await _pump(tester, registers: registers);
      expect(find.text('Attendance history is unavailable.'), findsOneWidget);
      registers.watchError = null;
      await tester.tap(_previous);
      await tester.pumpAndSettle();
      expect(find.text('Attendance history is unavailable.'), findsNothing);
    });
  });

  testWidgets('the back button returns to the page it was opened from', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(StudentDetailsScreen), findsNothing);
    expect(find.text('First page'), findsOneWidget);
  });

  group('accessibility', () {
    testWidgets('the name and section labels are headings', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      for (final heading in [
        'Aisyah binti Kamal',
        'Emergency contact',
        'Attendance',
        'Recent log',
      ]) {
        expect(
          tester.getSemantics(find.text(heading)),
          isSemantics(label: heading, isHeader: true),
        );
      }
      expect(find.bySemanticsLabel('Class 5 Bijak'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('counts and days are read as one phrase each', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, registers: _registers({DateTime(2026, 10, 20): _a}));
      expect(find.bySemanticsLabel('Absent: 1'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Attendance rate 0% · 1 school day'),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.byKey(const Key('student-month'))),
        isSemantics(label: 'October 2026', isLiveRegion: true),
      );
      expect(
        tester.getSemantics(find.text('Tue, 20 Oct')),
        isSemantics(label: 'Tuesday, 20 October 2026\nAbsent'),
      );
      semantics.dispose();
    });

    testWidgets('the phone number is read digit by digit', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      expect(
        find.bySemanticsLabel(RegExp(r'Phone: \+ 6 0 1 2 0 0 0 0 1 0 1$')),
        findsOneWidget,
      );
      semantics.dispose();
      expect(
        StudentDetailsScreen.spokenDigits('+60 12-345'),
        '+ 6 0 1 2 - 3 4 5',
      );
    });

    testWidgets('large text at 360 wide has no overflow and meets guidelines', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      setScreen(tester, const Size(360, 640), textScale: 2.0);
      await _pump(tester);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });

    for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('meets the contrast and tap target guidelines: '
            '${mode.label}, x$scale', (tester) async {
          final semantics = tester.ensureSemantics();
          // Tall, so every card is on screen and checked.
          setScreen(tester, const Size(390, 2600), textScale: scale);
          await _pump(
            tester,
            mode: mode,
            registers: _registers({
              DateTime(2026, 10, 19): _p,
              DateTime(2026, 10, 20): _l,
              DateTime(2026, 10, 21): _a,
            }),
          );
          expect(find.text('Wed, 21 Oct'), findsOneWidget);
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          semantics.dispose();
        });
      }
    }

    testWidgets('the counts are side by side, and stacked at text x2', (
      tester,
    ) async {
      Offset at(AttendanceStatus status) =>
          tester.getTopLeft(find.byKey(Key('count-${status.name}')));
      setScreen(tester, const Size(360, 2600));
      await _pump(tester, registers: _registers(_october));
      expect(at(_p).dy, at(_l).dy);
      expect(at(_p).dx, lessThan(at(_l).dx));
      expect(at(_l).dx, lessThan(at(_a).dx));

      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(at(_p).dx, at(_l).dx);
      expect(at(_p).dy, lessThan(at(_l).dy));
      expect(at(_l).dy, lessThan(at(_a).dy));
      expect(tester.takeException(), isNull);
    });

    for (final size in phoneSizes) {
      for (final scale in textScales) {
        testWidgets('no overflow at $size, text x$scale', (tester) async {
          setScreen(tester, size, textScale: scale);
          await _pump(
            tester,
            registers: _registers(_october),
            student: const Student(
              id: 's1',
              name: 'Wan Nur Iman Qistina Balqis binti Wan Azlan Shah',
              classId: '5-bijak',
              guardianName: 'Wan Azlan Shah bin Wan Ahmad Zulkarnain',
              guardianPhone: '+60120000101',
            ),
          );
          expect(tester.takeException(), isNull);
          await tester.drag(
            find.byKey(const Key('student-details-scroll')),
            const Offset(0, -6000),
          );
          await tester.pumpAndSettle();
          // The oldest day, at the end of the log.
          expect(find.text('Thu, 1 Oct').hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
