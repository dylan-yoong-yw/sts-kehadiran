import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/teacher.dart';
import 'package:sts_kehadiran/screens/admin/remove_class_teacher_screen.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';
import 'package:sts_kehadiran/widgets/search_picker.dart';

import 'fakes/fake_class_service.dart';
import 'fakes/fake_teacher_service.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

// Mr. Ali teaches two classes, Ms. Tan one; 5 Bijak has no class teacher.
const _ali = Teacher(
  id: 'ali',
  title: 'Mr.',
  name: 'Ali',
  classIds: ['4-cemerlang', '5-mesra'],
);
const _tan = Teacher(
  id: 'tan',
  title: 'Ms.',
  name: 'Tan',
  classIds: ['4-setia'],
);
const _classes = [
  SchoolClass(id: '4-cemerlang', name: '4 Cemerlang', teacherId: 'ali'),
  SchoolClass(id: '5-mesra', name: '5 Mesra', teacherId: 'ali'),
  SchoolClass(id: '4-setia', name: '4 Setia', teacherId: 'tan'),
  SchoolClass(id: '5-bijak', name: '5 Bijak'),
];

typedef _Services = ({FakeClassService classes, FakeTeacherService teachers});

_Services _services({List<SchoolClass> classes = _classes}) {
  final classService = FakeClassService(classes: classes);
  return (
    classes: classService,
    teachers: FakeTeacherService(
      classes: classService,
      teachers: const [_ali, _tan],
    ),
  );
}

Future<_Services> _pump(WidgetTester tester, [_Services? services]) async {
  final s = services ?? _services();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ClassService>.value(value: s.classes),
        Provider<TeacherService>.value(value: s.teachers),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const RemoveClassTeacherScreen(),
      ),
    ),
  );
  await tester.pump();
  return s;
}

final _classField = find.byKey(const Key('remove-class-field'));
final _submit = find.byKey(const Key('remove-submit'));
final _card = find.byKey(const Key('current-teacher-card'));

FilledButton _button(WidgetTester tester) =>
    tester.widget<FilledButton>(_submit);

Future<void> _visibleTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String className) async {
  await _visibleTap(tester, _classField);
  await tester.tap(find.text(className));
  await tester.pumpAndSettle();
}

Future<void> _confirmRemove(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, 'Remove'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadTestFont);

  testWidgets('starts with only the class field and a disabled Remove', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Remove Teacher from Class'), findsOneWidget);
    expect(find.text('Remove class teacher'), findsOneWidget);
    expect(find.text('Type in a class name or choose…'), findsOneWidget);
    expect(find.byKey(const Key('teacher-field')), findsNothing);
    expect(_card, findsNothing);
    expect(find.widgetWithText(FilledButton, 'Remove'), findsOneWidget);
    expect(_button(tester).onPressed, isNull);
  });

  group('class picker', () {
    testWidgets('lists only classes with a class teacher', (tester) async {
      await _pump(tester);
      await _visibleTap(tester, _classField);
      expect(find.byType(SearchPickerPage<String>), findsOneWidget);
      expect(find.text('4 Cemerlang'), findsOneWidget);
      expect(find.text('5 Mesra'), findsOneWidget);
      expect(find.text('4 Setia'), findsOneWidget);
      expect(find.text('Class teacher: Mr. Ali'), findsNWidgets(2));
      expect(find.text('Class teacher: Ms. Tan'), findsOneWidget);
      // No class teacher, so nothing to remove.
      expect(find.text('5 Bijak'), findsNothing);
      expect(find.text('No class teacher'), findsNothing);
    });

    testWidgets('searches by class name and says when nothing matches', (
      tester,
    ) async {
      await _pump(tester);
      await _visibleTap(tester, _classField);
      await tester.enterText(find.byKey(const Key('picker-search')), 'setia');
      await tester.pump();
      expect(find.text('4 Setia'), findsOneWidget);
      expect(find.text('4 Cemerlang'), findsNothing);

      await tester.enterText(find.byKey(const Key('picker-search')), 'bijak');
      await tester.pump();
      expect(find.text('No match for “bijak”.'), findsOneWidget);
    });

    testWidgets('says when no class has a class teacher', (tester) async {
      await _pump(
        tester,
        _services(
          classes: const [SchoolClass(id: '5-bijak', name: '5 Bijak')],
        ),
      );
      await _visibleTap(tester, _classField);
      expect(find.text('No classes have a class teacher yet.'), findsOneWidget);
    });
  });

  group('current class teacher card', () {
    testWidgets('names the teacher and their other classes', (tester) async {
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      expect(
        find.descendant(of: _classField, matching: find.text('4 Cemerlang')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _card,
          matching: find.text('Current class teacher: Mr. Ali'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _card,
          matching: find.text('Other classes: 5 Mesra'),
        ),
        findsOneWidget,
      );
      expect(_button(tester).onPressed, isNotNull);
    });

    testWidgets('says when the teacher has no other classes', (tester) async {
      await _pump(tester);
      await _choose(tester, '4 Setia');
      expect(find.text('Current class teacher: Ms. Tan'), findsOneWidget);
      expect(find.text('No other classes'), findsOneWidget);
    });

    testWidgets('is read as one item', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      expect(
        tester.getSemantics(find.text('Current class teacher: Mr. Ali')),
        isSemantics(
          label: 'Current class teacher: Mr. Ali\nOther classes: 5 Mesra',
        ),
      );
      semantics.dispose();
    });
  });

  group('removing', () {
    testWidgets('asks first, naming the teacher and the class', (tester) async {
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      await _visibleTap(tester, _submit);
      expect(find.text('Remove class teacher?'), findsOneWidget);
      expect(
        find.text(
          'Remove Mr. Ali as class teacher of 4 Cemerlang? '
          'Mr. Ali will no longer see this class.',
        ),
        findsOneWidget,
      );
      // The confirm button uses the error colours too.
      final scheme = Theme.of(tester.element(_submit)).colorScheme;
      final confirm = tester.widget<FilledButton>(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      expect(confirm.style?.backgroundColor?.resolve({}), scheme.error);
    });

    testWidgets('cancelling changes nothing and keeps the form', (
      tester,
    ) async {
      final s = await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      await _visibleTap(tester, _submit);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(s.teachers.removed, isEmpty);
      expect(s.classes['4-cemerlang']!.teacherId, 'ali');
      expect(_card, findsOneWidget);
      expect(_button(tester).onPressed, isNotNull);
    });

    testWidgets('removes the teacher, then says so and starts again', (
      tester,
    ) async {
      final s = await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      await _visibleTap(tester, _submit);
      await _confirmRemove(tester);

      expect(s.teachers.removed, ['4-cemerlang']);
      expect(s.classes['4-cemerlang']!.teacherId, isNull);
      // Mr. Ali loses only this class.
      expect(s.teachers['ali']!.classIds, ['5-mesra']);
      expect(
        find.text('4 Cemerlang now has no class teacher.'),
        findsOneWidget,
      );
      expect(find.text('Type in a class name or choose…'), findsOneWidget);
      expect(_card, findsNothing);
      expect(find.byKey(const Key('remove-note')), findsNothing);
      expect(_button(tester).onPressed, isNull);

      // The class is no longer offered.
      await _visibleTap(tester, _classField);
      expect(find.text('4 Cemerlang'), findsNothing);
    });

    testWidgets('shows a busy button while saving', (tester) async {
      final s = _services();
      s.teachers.writeGate = Completer();
      await _pump(tester, s);
      await _choose(tester, '4 Cemerlang');
      await _visibleTap(tester, _submit);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Remove'),
        ),
      );
      await tester.pump();
      expect(_button(tester).onPressed, isNull);
      expect(find.bySemanticsLabel('Saving'), findsOneWidget);
      s.teachers.writeGate!.complete();
      await tester.pumpAndSettle();
      expect(s.teachers.removed, ['4-cemerlang']);
    });

    testWidgets('a failed save says so and keeps the form', (tester) async {
      final s = _services();
      s.teachers.writeError = 'unavailable';
      await _pump(tester, s);
      await _choose(tester, '4 Cemerlang');
      await _visibleTap(tester, _submit);
      await _confirmRemove(tester);
      expect(
        find.text('Couldn’t save. Check your connection and try again.'),
        findsOneWidget,
      );
      expect(s.classes['4-cemerlang']!.teacherId, 'ali');
      expect(_card, findsOneWidget);
      expect(_button(tester).onPressed, isNotNull);
    });
  });

  testWidgets('clears the choice when the teacher is removed elsewhere', (
    tester,
  ) async {
    final s = await _pump(tester);
    await _choose(tester, '4 Cemerlang');
    // Another admin removes Mr. Ali first.
    await s.teachers.removeClassTeacher('4-cemerlang');
    await tester.pumpAndSettle();
    expect(_card, findsNothing);
    expect(_button(tester).onPressed, isNull);
    expect(
      find.text(
        '4 Cemerlang no longer has a class teacher. Choose another class.',
      ),
      findsOneWidget,
    );
  });

  group('loading', () {
    testWidgets('shows a spinner until teachers and classes arrive', (
      tester,
    ) async {
      final s = _services();
      s.classes.loading = true;
      await _pump(tester, s);
      expect(
        find.bySemanticsLabel('Loading teachers and classes'),
        findsOneWidget,
      );
      expect(_submit, findsNothing);
    });

    testWidgets('shows an error with a working retry', (tester) async {
      final s = _services();
      s.teachers.watchError = 'offline';
      await _pump(tester, s);
      expect(find.text('Couldn’t load teachers and classes.'), findsOneWidget);
      s.teachers.watchError = null;
      await tester.tap(find.widgetWithText(TextButton, 'Try again'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Remove class teacher'), findsOneWidget);
    });
  });

  group('accessibility', () {
    testWidgets('the class field announces its label and value', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      expect(
        tester.getSemantics(_classField),
        isSemantics(
          label: 'Class',
          value: 'Not chosen',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await _choose(tester, '4 Cemerlang');
      expect(
        tester.getSemantics(_classField),
        isSemantics(label: 'Class', value: '4 Cemerlang'),
      );
      semantics.dispose();
    });

    testWidgets('the chosen class leaves no gap at 200% text', (tester) async {
      setScreen(tester, const Size(360, 640), textScale: 2);
      await _pump(tester);
      final empty = tester.getSize(_classField).height;
      await _choose(tester, '4 Cemerlang');
      final value = find.descendant(
        of: _classField,
        matching: find.text('4 Cemerlang'),
      );
      // The field fits its one-line value, not the two-line hint.
      expect(tester.getSize(_classField).height, lessThan(empty));
      expect(
        tester.getRect(_classField).bottom - tester.getRect(value).bottom,
        lessThan(32),
      );
    });

    testWidgets('Remove uses the theme’s error colours', (tester) async {
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      final scheme = Theme.of(tester.element(_submit)).colorScheme;
      final style = _button(tester).style!;
      expect(style.backgroundColor?.resolve({}), scheme.error);
      expect(style.foregroundColor?.resolve({}), scheme.onError);
    });

    testWidgets('meets tap target, label and contrast guidelines', (
      tester,
    ) async {
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      for (final finder in [_classField, _submit]) {
        expect(tester.getSize(finder).height, greaterThanOrEqualTo(48));
      }
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      // And the dialog.
      await _visibleTap(tester, _submit);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });

    for (final size in phoneSizes) {
      for (final scale in textScales) {
        testWidgets('no overflow at $size, text x$scale', (tester) async {
          setScreen(tester, size, textScale: scale);
          await _pump(tester);
          await _choose(tester, '4 Cemerlang');
          await tester.ensureVisible(_card);
          await tester.pumpAndSettle();
          expect(_submit.hitTestable(), findsOneWidget);
          await _visibleTap(tester, _submit);
          expect(find.text('Remove class teacher?'), findsOneWidget);
          await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
          await tester.pumpAndSettle();
          await _visibleTap(tester, _classField);
          expect(find.text('4 Setia'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
