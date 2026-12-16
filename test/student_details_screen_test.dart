import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/screens/shared/student_details_screen.dart';

import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

const _aisyah = Student(
  id: 's1',
  name: 'Aisyah binti Kamal',
  classId: '5-bijak',
  guardianName: 'Kamal bin Yusof',
  guardianPhone: '+60120000101',
);

/// [student]'s details, opened from a first page so it has a back button.
Future<void> _pump(
  WidgetTester tester, {
  Student student = _aisyah,
  bool canEdit = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => canEdit
                  ? Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => StudentDetailsScreen(
                          student: student,
                          className: '5 Bijak',
                          canEdit: true,
                        ),
                      ),
                    )
                  : StudentDetailsScreen.open(
                      Navigator.of(context),
                      student: student,
                      className: '5 Bijak',
                    ),
              child: const Text('First page'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('First page'));
  await tester.pumpAndSettle();
}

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
    expect(find.text('Student details'), findsOneWidget);
    expect(find.text('Aisyah binti Kamal'), findsOneWidget);
    expect(find.text('5 Bijak'), findsOneWidget);
    expect(find.text('Emergency contact'), findsOneWidget);
    expect(find.text('Guardian: Kamal bin Yusof'), findsOneWidget);
    expect(_shown('Phone: +60120000101'), findsOneWidget);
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
    expect(find.text('Guardian: Not recorded'), findsOneWidget);
    expect(find.text('Phone: Not recorded'), findsOneWidget);
  });

  testWidgets('is read-only: no edit, archive, transfer or delete', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Edit'), findsNothing);
    for (final action in ['Edit', 'Archive', 'Transfer', 'Delete']) {
      expect(find.textContaining(action), findsNothing, reason: action);
    }
    expect(find.byType(IconButton), findsOneWidget);
    expect(find.byKey(const Key('edit-student-information')), findsNothing);
  });

  testWidgets('teacher sees Edit when canEdit is true', (tester) async {
    await _pump(tester, canEdit: true);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.byKey(const Key('edit-student-information')), findsOneWidget);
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
    testWidgets('the name and "Emergency contact" are headings', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      for (final heading in ['Aisyah binti Kamal', 'Emergency contact']) {
        expect(
          tester.getSemantics(find.text(heading)),
          isSemantics(label: heading, isHeader: true),
        );
      }
      expect(find.bySemanticsLabel('Class 5 Bijak'), findsOneWidget);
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

    for (final scale in [1.0, 2.0]) {
      testWidgets('meets the contrast and tap target guidelines at x$scale', (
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
          await _pump(
            tester,
            student: const Student(
              id: 's3',
              name: 'Wan Nur Iman Qistina Balqis binti Wan Azlan Shah',
              classId: '5-bijak',
              guardianName: 'Wan Azlan Shah bin Wan Ahmad Zulkarnain',
              guardianPhone: '+60120000101',
            ),
          );
          expect(tester.takeException(), isNull);
          await tester.drag(
            find.byKey(const Key('student-details-scroll')),
            const Offset(0, -2000),
          );
          await tester.pumpAndSettle();
          expect(_shown('Phone: +60120000101').hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
