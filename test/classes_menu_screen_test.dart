import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/teacher.dart';
import 'package:sts_kehadiran/screens/admin/classes_menu_screen.dart';
import 'package:sts_kehadiran/screens/admin/manage_classes_screen.dart';
import 'package:sts_kehadiran/screens/admin/student_management_screen.dart';
import 'package:sts_kehadiran/screens/admin/transfer_student_screen.dart';
import 'package:sts_kehadiran/widgets/gradient_button.dart';
import 'package:sts_kehadiran/screens/admin/remove_class_teacher_screen.dart';
import 'package:sts_kehadiran/screens/admin/teacher_assignment_screen.dart';

import 'fakes/fake_teacher_service.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

Future<void> _pump(WidgetTester tester) async {
  final classes = fakeClasses();
  await tester.pumpWidget(
    adminScreenApp(
      const ClassesMenuScreen(),
      attendance: fakeAttendance(),
      classes: classes,
      teachers: FakeTeacherService(
        classes: classes,
        teachers: const [Teacher(id: 't1', title: 'Mr.', name: 'Ali')],
      ),
      schoolAdmin: fakeSchoolAdmin(classes),
    ),
  );
  await tester.pump();
}

/// The menu's options, top to bottom: key, label and the page it opens.
const _options = [
  ('view-student-list', 'View Student List', StudentManagementScreen),
  ('manage-classes', 'Manage Classes', ManageClassesScreen),
  ('transfer-student-record', 'Transfer Student Record', TransferStudentScreen),
  ('assign-teacher', 'Assign teacher to class', TeacherAssignmentScreen),
  ('remove-teacher', 'Remove teacher from class', RemoveClassTeacherScreen),
];

Finder _button(String key) => find.byKey(Key(key));

void main() {
  setUpAll(loadTestFont);

  testWidgets('shows "Student Management" and the 5 options in order', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Student Management'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    double? previousTop;
    for (final (key, label, _) in _options) {
      expect(
        find.descendant(of: _button(key), matching: find.text(label)),
        findsOneWidget,
      );
      final top = tester.getTopLeft(_button(key)).dy;
      if (previousTop != null) expect(top, greaterThan(previousTop));
      previousTop = top;
    }
  });

  testWidgets('the buttons are equal width, in the primary style, and '
      'centred on the page', (tester) async {
    setScreen(tester, const Size(390, 844));
    await _pump(tester);
    final widths = {
      for (final (key, _, _) in _options) tester.getSize(_button(key)).width,
    };
    expect(widths, hasLength(1));
    for (final (key, _, _) in _options) {
      expect(
        find.descendant(
          of: _button(key),
          matching: find.byType(GradientButton),
        ),
        findsOneWidget,
      );
    }
    // The group sits halfway down the page below the title bar.
    final bodyTop = tester.getBottomLeft(find.byType(AppBar)).dy;
    final groupMiddle =
        (tester.getTopLeft(_button(_options.first.$1)).dy +
            tester.getBottomLeft(_button(_options.last.$1)).dy) /
        2;
    expect(groupMiddle, moreOrLessEquals((bodyTop + 844) / 2, epsilon: 1));
    final screenMiddle = 390 / 2;
    expect(
      tester.getCenter(_button('manage-classes')).dx,
      moreOrLessEquals(screenMiddle, epsilon: 1),
    );
  });

  for (final (key, label, page) in _options) {
    testWidgets('"$label" opens its page; back returns to the menu', (
      tester,
    ) async {
      await _pump(tester);
      await tester.ensureVisible(_button(key));
      await tester.pumpAndSettle();
      await tester.tap(_button(key));
      await tester.pumpAndSettle();
      expect(find.byType(page), findsOneWidget);
      expect(find.byType(ClassesMenuScreen).hitTestable(), findsNothing);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(page), findsNothing);
      expect(find.byType(ClassesMenuScreen).hitTestable(), findsOneWidget);
    });
  }

  group('accessibility', () {
    testWidgets('each option is a labelled button at least 48 dp tall', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      for (final (key, label, _) in _options) {
        final button = find.bySemanticsLabel(label);
        expect(button, findsOneWidget, reason: label);
        expect(
          tester.getSemantics(button),
          isSemantics(isButton: true, hasTapAction: true),
          reason: label,
        );
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(_button(key)).height, greaterThanOrEqualTo(48));
      }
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
          await _pump(tester);
          expect(tester.takeException(), isNull);
          // Every option can be reached, scrolling if the text is large.
          for (final (key, _, _) in _options) {
            await tester.ensureVisible(_button(key));
            await tester.pumpAndSettle();
            expect(_button(key).hitTestable(), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
