import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/date_format.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/screens/teacher/attendance_screen.dart';
import 'package:sts_kehadiran/services/my_classes_service.dart';
import 'package:sts_kehadiran/services/register_service.dart';

import 'package:sts_kehadiran/services/student_service.dart';
import 'package:sts_kehadiran/services/teacher_exceptions.dart';

import 'fakes/fake_attendance_service.dart';
import 'fakes/fake_class_service.dart';
import 'fakes/fake_my_classes_service.dart';
import 'fakes/fake_register_service.dart';
import 'fakes/fake_student_service.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

const _teacherUid = 'teacher-ali';

const _classes = [
  SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: _teacherUid),
  SchoolClass(id: '5-cerdik', name: '5 Cerdik', teacherId: _teacherUid),
];

const _students = [
  Student(id: 's1', name: 'Alvin Jong', classId: '5-bijak'),
  Student(id: 's2', name: 'Ivy Tiong', classId: '5-bijak'),
  Student(id: 's3', name: 'Muhammad Hafiz bin Abdullah', classId: '5-bijak'),
  Student(id: 's4', name: 'Tan Mei Ling', classId: '5-bijak'),
  Student(
    id: 's5',
    name: 'Archived Student',
    classId: '5-bijak',
    status: StudentStatus.archived,
  ),
  Student(id: 'c1', name: 'Chong Jia Hao', classId: '5-cerdik'),
];

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

typedef _Services = ({
  FakeClassService classes,
  FakeAttendanceService attendance,
  FakeMyClassesService myClasses,
  FakeStudentService students,
  FakeRegisterService registers,
});

_Services _services({
  List<SchoolClass> classes = _classes,
  List<Student> students = _students,
  List<AttendanceRegister> registers = const [],
}) {
  final classService = FakeClassService(classes: classes, students: students);
  final attendanceService = fakeAttendance(registers);
  return (
    classes: classService,
    attendance: attendanceService,
    myClasses: FakeMyClassesService(
      classes: classService,
      currentUid: () => _teacherUid,
    ),
    students: FakeStudentService(
      classes: classService,
      currentUid: () => _teacherUid,
    ),
    registers: FakeRegisterService(
      attendance: attendanceService,
      classes: classService,
      currentUid: () => _teacherUid,
    ),
  );
}

Future<_Services> _pump(WidgetTester tester, [_Services? services]) async {
  final s = services ?? _services();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<MyClassesService>.value(value: s.myClasses),
        Provider<StudentService>.value(value: s.students),
        Provider<RegisterService>.value(value: s.registers),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: AttendanceScreen()),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return s;
}

Finder _row(String id) => find.byKey(Key('attendance-student-$id'));
final _markRemaining = find.byKey(
  const Key('attendance-mark-remaining-present'),
);
final _submitButton = find.byKey(const Key('attendance-submit-button'));
final _scrollView = find.byKey(const Key('daily-attendance-scroll'));

Future<void> _tapRow(WidgetTester tester, String id) async {
  final finder = _row(id);
  await tester.scrollUntilVisible(
    finder,
    100,
    scrollable: find.descendant(
      of: _scrollView,
      matching: find.byType(Scrollable),
    ),
  );
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  setUpAll(loadTestFont);

  group('marking and filtering', () {
    testWidgets(
      'shows active students unmarked and cycles Present -> Absent -> '
      'Late -> Present',
      (tester) async {
        setScreen(tester, const Size(412, 915));
        await _pump(tester);

        expect(find.text('5 Bijak'), findsWidgets);
        expect(find.text('All students (4)'), findsOneWidget);
        expect(find.text('Archived Student'), findsNothing);
        expect(find.text('0 of 4 marked'), findsOneWidget);
        expect(find.bySemanticsLabel('Present: 0'), findsOneWidget);
        expect(find.bySemanticsLabel('Absent: 0'), findsOneWidget);
        expect(find.bySemanticsLabel('Late: 0'), findsOneWidget);

        await _tapRow(tester, 's1');
        expect(
          find.descendant(of: _row('s1'), matching: find.text('Present')),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Present: 1'), findsOneWidget);
        expect(find.text('1 of 4 marked'), findsOneWidget);

        await _tapRow(tester, 's1');
        expect(
          find.descendant(of: _row('s1'), matching: find.text('Absent')),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Present: 0'), findsOneWidget);
        expect(find.bySemanticsLabel('Absent: 1'), findsOneWidget);

        await _tapRow(tester, 's1');
        expect(
          find.descendant(of: _row('s1'), matching: find.text('Late')),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Absent: 0'), findsOneWidget);
        expect(find.bySemanticsLabel('Late: 1'), findsOneWidget);

        await _tapRow(tester, 's1');
        expect(
          find.descendant(of: _row('s1'), matching: find.text('Present')),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Late: 0'), findsOneWidget);
        expect(find.bySemanticsLabel('Present: 1'), findsOneWidget);
      },
    );

    testWidgets('mark remaining Present fills unmarked students and keeps '
        'existing absences and late marks', (tester) async {
      setScreen(tester, const Size(412, 915));
      await _pump(tester);

      // Mark s2 Absent (2 taps) and s3 Late (3 taps).
      await _tapRow(tester, 's2');
      await _tapRow(tester, 's2');
      await _tapRow(tester, 's3');
      await _tapRow(tester, 's3');
      await _tapRow(tester, 's3');

      await tester.tap(_markRemaining);
      await tester.pump();

      expect(
        find.descendant(of: _row('s1'), matching: find.text('Present')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _row('s2'), matching: find.text('Absent')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _row('s3'), matching: find.text('Late')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _row('s4'), matching: find.text('Present')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Present: 2'), findsOneWidget);
      expect(find.bySemanticsLabel('Absent: 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Late: 1'), findsOneWidget);
      expect(_markRemaining, findsNothing);
    });
  });

  group('submitting', () {
    testWidgets('refuses incomplete submission and shows validation message', (
      tester,
    ) async {
      setScreen(tester, const Size(412, 915));
      final s = await _pump(tester);

      await _tapRow(tester, 's1');
      await tester.tap(_submitButton);
      await tester.pumpAndSettle();

      expect(s.registers.submissions, isEmpty);
      expect(find.text('3 students have not been marked yet.'), findsOneWidget);
    });

    testWidgets('submits marked register, switches to Update, and handles '
        'offline queue', (tester) async {
      setScreen(tester, const Size(412, 915));
      final s = await _pump(tester);

      // Mark s4 Absent, then mark remaining Present.
      await _tapRow(tester, 's4');
      await _tapRow(tester, 's4');
      await tester.tap(_markRemaining);
      await tester.pump();

      await tester.tap(_submitButton);
      await tester.pumpAndSettle();

      expect(s.registers.submissions, hasLength(1));
      expect(s.registers.submissions.single.$1, '5-bijak');
      expect(s.registers.submissions.single.$3, {
        's1': AttendanceStatus.present,
        's2': AttendanceStatus.present,
        's3': AttendanceStatus.present,
        's4': AttendanceStatus.absent,
      });
      expect(find.text('Sent'), findsOneWidget);
      expect(find.text('Update'), findsOneWidget);

      // Let the 'Sent' SnackBar dismiss so it doesn't cover the submit button.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      // Offline resubmission queues cleanly.
      s.registers.offline = true;
      await _tapRow(tester, 's1'); // Present -> Absent
      await tester.tap(_submitButton);
      await tester.pumpAndSettle();

      expect(s.registers.submissions, hasLength(2));
      expect(
        find.text("Saved offline - will send when you're back online"),
        findsOneWidget,
      );
    });

    testWidgets('shows busy state while saving', (tester) async {
      setScreen(tester, const Size(412, 915));
      final s = await _pump(tester);
      s.registers.writeGate = Completer();

      await tester.tap(_markRemaining);
      await tester.pump();
      await tester.tap(_submitButton);
      await tester.pump();

      expect(find.bySemanticsLabel('Saving attendance'), findsOneWidget);

      s.registers.writeGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Sent'), findsOneWidget);
    });

    testWidgets('shows error banner if submission fails', (tester) async {
      setScreen(tester, const Size(412, 915));
      final s = await _pump(tester);
      s.registers.writeError = const NotAvailableOfflineException();

      await tester.tap(_markRemaining);
      await tester.pump();
      await tester.tap(_submitButton);
      await tester.pumpAndSettle();

      expect(find.textContaining('Connect to the internet'), findsOneWidget);
      expect(s.registers.submissions, isEmpty);
    });
  });

  testWidgets("updating a register keeps a transferred student's mark", (
    tester,
  ) async {
    setScreen(tester, const Size(412, 915));
    final today = _today();
    // c1 was marked in 5 Bijak this morning, then moved to 5 Cerdik.
    final register = AttendanceRegister(
      classId: '5-bijak',
      className: '5 Bijak',
      date: today,
      teacherId: _teacherUid,
      entries: const {
        's1': AttendanceStatus.present,
        's2': AttendanceStatus.present,
        's3': AttendanceStatus.present,
        's4': AttendanceStatus.present,
        'c1': AttendanceStatus.late,
      },
      submittedAt: today,
    );
    final s = await _pump(tester, _services(registers: [register]));
    bool canUpdate() => tester.widget<FilledButton>(_submitButton).enabled;

    // Nothing to update until the teacher changes a mark.
    expect(_row('c1'), findsNothing);
    expect(canUpdate(), isFalse);

    await _tapRow(tester, 's1'); // Present -> Absent
    expect(canUpdate(), isTrue);
    await tester.tap(_submitButton);
    await tester.pumpAndSettle();

    expect(s.attendance[register.id]!.entries, {
      's1': AttendanceStatus.absent,
      's2': AttendanceStatus.present,
      's3': AttendanceStatus.present,
      's4': AttendanceStatus.present,
      'c1': AttendanceStatus.late,
    });
  });

  group('locked register', () {
    testWidgets('processed register locks rows and disables Update', (
      tester,
    ) async {
      setScreen(tester, const Size(412, 915));
      final today = _today();
      final processed = AttendanceRegister(
        classId: '5-bijak',
        className: '5 Bijak',
        date: today,
        teacherId: _teacherUid,
        entries: const {
          's1': AttendanceStatus.present,
          's2': AttendanceStatus.present,
          's3': AttendanceStatus.absent,
          's4': AttendanceStatus.late,
        },
        submittedAt: today,
      ).markedProcessed(by: 'admin-1', at: today);

      await _pump(tester, _services(registers: [processed]));

      expect(
        find.text(
          'Processed by the office — this register is locked and cannot be edited.',
        ),
        findsOneWidget,
      );
      expect(find.text('Processed by the office'), findsOneWidget);
      expect(_markRemaining, findsNothing);

      // Tapping a student row does not alter their mark.
      await _tapRow(tester, 's3');
      expect(
        find.descendant(of: _row('s3'), matching: find.text('Absent')),
        findsOneWidget,
      );

      final button = tester.widget<FilledButton>(_submitButton);
      expect(button.onPressed, isNull);
    });
  });

  group('submitted absent students and guardian contact', () {
    testWidgets('shows only absent and late students with contact details', (
      tester,
    ) async {
      setScreen(tester, const Size(412, 915));
      final students = [
        ..._students.take(1),
        const Student(
          id: 's2',
          name: 'Ivy Tiong',
          classId: '5-bijak',
          guardianName: 'Lee Tiong',
          guardianPhone: '+60123456789',
        ),
        const Student(
          id: 's3',
          name: 'Muhammad Hafiz bin Abdullah',
          classId: '5-bijak',
          guardianName: 'Hafiz Parent',
          guardianPhone: '+60112223333',
        ),
        ..._students.skip(3),
      ];
      await _pump(tester, _services(students: students));

      await _tapRow(tester, 's2');
      await _tapRow(tester, 's2');
      await _tapRow(tester, 's3');
      await _tapRow(tester, 's3');
      await _tapRow(tester, 's3');
      await tester.ensureVisible(_markRemaining);
      await tester.tap(_markRemaining);
      await tester.ensureVisible(_submitButton);
      await tester.tap(_submitButton);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Absent students'),
        100,
        scrollable: find.descendant(
          of: _scrollView,
          matching: find.byType(Scrollable),
        ),
      );

      expect(find.text('Ivy Tiong'), findsNWidgets(2));
      expect(find.text('Lee Tiong · +60123456789'), findsOneWidget);
      expect(find.text('Muhammad Hafiz bin Abdullah'), findsNWidgets(2));
      expect(find.text('Hafiz Parent · +60112223333'), findsOneWidget);
      // Present students remain in the attendance roster, but must not be
      // duplicated in the submitted absent-students follow-up list.
      expect(find.text('Alvin Jong'), findsOneWidget);
      expect(find.text('Tan Mei Ling'), findsOneWidget);

      await tester.tap(find.widgetWithText(ListTile, 'Ivy Tiong'));
      await tester.pumpAndSettle();
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      await tester.tap(find.byKey(const Key('copyable-phone-number')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(copied, '+60123456789');
      expect(find.text('Emergency phone copied.'), findsOneWidget);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    testWidgets('a student since transferred shows as "Transferred student", '
        'and an archived one by name', (tester) async {
      setScreen(tester, const Size(412, 915));
      final today = _today();
      final register = AttendanceRegister(
        classId: '5-bijak',
        className: '5 Bijak',
        date: today,
        teacherId: _teacherUid,
        entries: const {
          's1': AttendanceStatus.present,
          's2': AttendanceStatus.present,
          's3': AttendanceStatus.present,
          's4': AttendanceStatus.present,
          // Archived since, and still in the class's records.
          's5': AttendanceStatus.absent,
          // Now in 5 Cerdik.
          'c1': AttendanceStatus.absent,
        },
        submittedAt: today,
      );
      await _pump(tester, _services(registers: [register]));
      await tester.scrollUntilVisible(
        find.text('Transferred student'),
        100,
        scrollable: find.descendant(
          of: _scrollView,
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text('Transferred student'), findsOneWidget);
      expect(find.text('Archived Student'), findsOneWidget);
      expect(find.text('Unknown student'), findsNothing);
      // Neither is on the list to mark.
      expect(_row('s5'), findsNothing);
      expect(_row('c1'), findsNothing);
    });

    testWidgets('shows All present for a submitted all-present register', (
      tester,
    ) async {
      setScreen(tester, const Size(412, 915));
      final date = _today();
      final submitted = AttendanceRegister(
        classId: '5-bijak',
        className: '5 Bijak',
        date: date,
        teacherId: _teacherUid,
        entries: const {
          's1': AttendanceStatus.present,
          's2': AttendanceStatus.present,
          's3': AttendanceStatus.present,
          's4': AttendanceStatus.present,
        },
        submittedAt: date,
      );
      await _pump(tester, _services(registers: [submitted]));
      await tester.scrollUntilVisible(
        find.text('Absent students'),
        100,
        scrollable: find.descendant(
          of: _scrollView,
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text('All present'), findsOneWidget);
    });
  });

  group('states', () {
    testWidgets('loading classes, error + retry, and unassigned teacher', (
      tester,
    ) async {
      final s = _services()..myClasses.loading = true;
      await _pump(tester, s);
      expect(find.bySemanticsLabel('Loading attendance'), findsOneWidget);

      final errServices = _services()
        ..myClasses.watchError = Exception('offline');
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, errServices);
      expect(find.text('Couldn’t load classes.'), findsOneWidget);

      errServices.myClasses.watchError = null;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();
      expect(find.text('5 Bijak'), findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, _services(classes: const []));
      expect(
        find.text(
          'You are not assigned to a class yet. Ask an admin to assign your class first.',
        ),
        findsOneWidget,
      );
    });
  });

  group('class selection', () {
    final classPicker = find.byKey(const Key('teacher-class-picker'));

    testWidgets('a teacher with several classes picks one from a dropdown '
        'of class names', (tester) async {
      // A phone screen: the default 800x600 one is too short to show the
      // first row under the header.
      setScreen(tester, const Size(412, 915));
      await _pump(tester);
      expect(_row('s1'), findsOneWidget);

      await tester.tap(classPicker);
      await tester.pumpAndSettle();
      // The open list shows each class by name only, no class ID.
      expect(find.text('5 Cerdik'), findsOneWidget);
      expect(find.textContaining('Class ID'), findsNothing);

      await tester.tap(find.text('5 Cerdik'));
      await tester.pumpAndSettle();
      expect(_row('c1'), findsOneWidget);
      expect(_row('s1'), findsNothing);
      expect(
        find.descendant(of: classPicker, matching: find.text('5 Cerdik')),
        findsOneWidget,
      );
    });

    testWidgets('a teacher with one class has no class dropdown', (
      tester,
    ) async {
      await _pump(tester, _services(classes: [_classes.first]));
      expect(_row('s1'), findsOneWidget);
      expect(classPicker, findsNothing);
    });

    testWidgets('with several classes, the dropdown alone names the class', (
      tester,
    ) async {
      await _pump(tester);
      // Every "5 Bijak" on screen is in the dropdown: no heading repeats it.
      expect(
        find.text('5 Bijak').evaluate().length,
        find
            .descendant(of: classPicker, matching: find.text('5 Bijak'))
            .evaluate()
            .length,
      );
    });

    testWidgets('the date is large and announced as a heading', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      final date = find.byKey(const Key('attendance-date'));
      final text = tester.widget<Text>(date);
      expect(text.data, DateFormats.long(_today()));
      expect(text.style?.fontSize, 19);
      expect(
        tester.getSemantics(date),
        isSemantics(label: DateFormats.long(_today()), isHeader: true),
      );
      semantics.dispose();
    });

    testWidgets('the class dropdown starts 24 below the title bar', (
      tester,
    ) async {
      await _pump(tester);
      final bar = tester.getBottomLeft(find.byType(AppBar)).dy;
      expect(tester.getTopLeft(classPicker).dy - bar, 24);
    });

    testWidgets('with one class, its name starts 24 below the title bar', (
      tester,
    ) async {
      await _pump(tester, _services(classes: [_classes.first]));
      final bar = tester.getBottomLeft(find.byType(AppBar)).dy;
      final name = find.descendant(
        of: _scrollView,
        matching: find.text(_classes.first.name),
      );
      expect(tester.getTopLeft(name.first).dy - bar, 24);
    });
  });

  group('accessibility', () {
    testWidgets(
      'student rows and buttons meet tap target and semantics checks',
      (tester) async {
        final semantics = tester.ensureSemantics();
        setScreen(tester, const Size(412, 915));
        await _pump(tester);

        for (final id in ['s1', 's2', 's3', 's4']) {
          expect(tester.getSize(_row(id)).height, greaterThanOrEqualTo(48));
        }
        expect(
          tester
              .getSize(find.byKey(const Key('attendance-change-date')))
              .height,
          greaterThanOrEqualTo(48),
        );
        expect(tester.getSize(_submitButton).height, greaterThanOrEqualTo(48));

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      },
    );

    for (final scale in [1.0, 2.0]) {
      testWidgets('meets contrast and tap target guidelines at x$scale', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        setScreen(tester, const Size(390, 844), textScale: scale);
        await _pump(tester);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        semantics.dispose();
      });
    }

    for (final size in phoneSizes) {
      for (final scale in textScales) {
        testWidgets('no overflow at $size, text x$scale', (tester) async {
          setScreen(tester, size, textScale: scale);
          final longStudents = [
            for (var i = 0; i < 20; i++)
              Student(
                id: 'x$i',
                name: 'Aishah Nur Qistina Balqis binti Wan Azlan Shah $i',
                classId: '5-bijak',
              ),
          ];
          await _pump(tester, _services(students: longStudents));
          expect(tester.takeException(), isNull);

          await tester.drag(_scrollView, const Offset(0, -4000));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(_submitButton.hitTestable(), findsOneWidget);
        });
      }
    }

    testWidgets('state messages fit at 360x640 with text x2', (tester) async {
      setScreen(tester, const Size(360, 640), textScale: 2);
      final s = _services()..myClasses.watchError = Exception('offline');
      await _pump(tester, s);
      expect(find.text('Try again'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
