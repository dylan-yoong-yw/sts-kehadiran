import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/transfer_hours.dart';
import 'package:sts_kehadiran/screens/admin/transfer_student_screen.dart';

import 'fakes/fake_attendance_service.dart';
import 'fakes/fake_class_service.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

/// The instant it is this time in Malaysia (UTC+8) in October 2026,
/// whatever the time zone of the computer running the test. The 21st is a
/// Wednesday.
DateTime _malaysia(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 10, day, hour - 8, minute);

final _submit = find.byKey(const Key('transfer-submit'));
final _firstDialog = find.text('Transfer student to this class?');
final _yearDialog = find.text('It’s a different year, confirm transfer?');

bool _enabled(WidgetTester tester) =>
    tester.widget<FilledButton>(_submit).onPressed != null;

/// Pumps the screen with Tan Mei Ling (s2) of 5 Bijak chosen, moving to
/// [to], when the time is [now].
Future<({FakeClassService classes, FakeAttendanceService attendance})> _pump(
  WidgetTester tester, {
  required DateTime Function() now,
  String to = '5 Mesra',
}) async {
  final classes = fakeClasses();
  final attendance = fakeAttendance();
  await tester.pumpWidget(
    adminScreenApp(
      TransferStudentScreen(
        initialClassId: '5-bijak',
        initialStudentId: 's2',
        now: now,
      ),
      attendance: attendance,
      classes: classes,
    ),
  );
  await tester.pumpAndSettle();
  final toClass = find.byKey(const Key('transfer-to-class'));
  await tester.ensureVisible(toClass);
  await tester.pumpAndSettle();
  await tester.tap(toClass);
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('picker-search')), to);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, to));
  await tester.pumpAndSettle();
  return (classes: classes, attendance: attendance);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

// Classes → Transfer Student Record (FR-09).
void main() {
  setUpAll(loadTestFont);

  group('school hours', () {
    testWidgets('on a weekday before 2:30 PM, Transfer is disabled and the '
        'screen says why', (tester) async {
      setScreen(tester, const Size(390, 844));
      final s = await _pump(tester, now: () => _malaysia(21, 14, 29));

      expect(find.text(transferHoursMessage), findsOneWidget);
      expect(_enabled(tester), isFalse);
      await tester.tap(_submit, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(_firstDialog, findsNothing);
      expect(s.classes.student('s2')!.classId, '5-bijak');
    });

    for (final (label, now) in [
      ('on a weekday from 2:30 PM', _malaysia(21, 14, 30)),
      ('on Saturday morning', _malaysia(24, 9)),
      ('on Sunday morning', _malaysia(25, 9)),
    ]) {
      testWidgets('$label, Transfer is enabled', (tester) async {
        setScreen(tester, const Size(390, 844));
        await _pump(tester, now: () => now);
        expect(_enabled(tester), isTrue);
        expect(find.text(transferHoursMessage), findsNothing);
      });
    }

    testWidgets('Transfer turns on by itself at 2:30 PM', (tester) async {
      setScreen(tester, const Size(390, 844));
      var now = _malaysia(21, 14, 29);
      await _pump(tester, now: () => now);
      expect(_enabled(tester), isFalse);

      now = _malaysia(21, 14, 30);
      await tester.pump(const Duration(seconds: 15));
      expect(_enabled(tester), isTrue);
      expect(find.text(transferHoursMessage), findsNothing);
    });

    testWidgets('refused if school hours start while confirming', (
      tester,
    ) async {
      setScreen(tester, const Size(390, 844));
      // Sunday night, then just after midnight on Monday.
      var now = _malaysia(25, 23, 59);
      final s = await _pump(tester, now: () => now);
      await _tap(tester, _submit);
      now = _malaysia(26, 0);
      await _tap(tester, find.widgetWithText(TextButton, 'Transfer'));

      expect(s.classes.student('s2')!.classId, '5-bijak');
      expect(find.text(transferHoursMessage), findsWidgets);
    });
  });

  group('confirming', () {
    testWidgets('a same-year transfer asks first', (tester) async {
      setScreen(tester, const Size(390, 844));
      final s = await _pump(tester, now: () => _malaysia(21, 15));

      await _tap(tester, _submit);
      expect(_firstDialog, findsOneWidget);
      expect(
        find.text('Transfer Tan Mei Ling from 5 Bijak to 5 Mesra?'),
        findsOneWidget,
      );
      await _tap(tester, find.widgetWithText(FilledButton, 'Cancel'));
      expect(s.classes.student('s2')!.classId, '5-bijak');

      await _tap(tester, _submit);
      await _tap(tester, find.widgetWithText(TextButton, 'Transfer'));
      expect(_yearDialog, findsNothing);
      expect(s.classes.student('s2')!.classId, '5-mesra');
      expect(find.text('Tan Mei Ling transferred to 5 Mesra.'), findsOneWidget);
    });

    testWidgets('a different-year transfer asks twice', (tester) async {
      setScreen(tester, const Size(390, 844));
      final s = await _pump(
        tester,
        now: () => _malaysia(21, 15),
        to: '1 Amanah',
      );

      await _tap(tester, _submit);
      expect(_firstDialog, findsOneWidget);
      await _tap(tester, find.widgetWithText(TextButton, 'Transfer'));
      expect(_yearDialog, findsOneWidget);
      expect(s.classes.student('s2')!.classId, '5-bijak');
      await _tap(tester, find.widgetWithText(FilledButton, 'Cancel'));
      expect(s.classes.student('s2')!.classId, '5-bijak');

      await _tap(tester, _submit);
      await _tap(tester, find.widgetWithText(TextButton, 'Transfer'));
      await _tap(tester, find.widgetWithText(TextButton, 'Confirm'));
      expect(s.classes.student('s2')!.classId, '1-amanah');
    });
  });

  testWidgets('no switch to move today’s mark, and no mark moves', (
    tester,
  ) async {
    setScreen(tester, const Size(390, 844));
    final s = await _pump(tester, now: () => _malaysia(21, 15));
    final mesra = testRegister('5-mesra');
    s.attendance.put(mesra);
    expect(find.byType(Switch), findsNothing);

    await _tap(tester, _submit);
    await _tap(tester, find.widgetWithText(TextButton, 'Transfer'));
    expect(s.classes.student('s2')!.classId, '5-mesra');
    expect(s.attendance[bijakRegister.id], bijakRegister);
    expect(s.attendance[mesra.id], mesra);
  });

  group('layout', () {
    for (final size in phoneSizes) {
      for (final scale in textScales) {
        testWidgets('no overflow at $size, text x$scale', (tester) async {
          setScreen(tester, size, textScale: scale);
          await _pump(tester, now: () => _malaysia(21, 9));
          expect(find.text(transferHoursMessage), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
