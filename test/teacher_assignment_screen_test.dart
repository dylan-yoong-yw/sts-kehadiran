import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/teacher.dart';
import 'package:sts_kehadiran/screens/admin/teacher_assignment_screen.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';
import 'package:sts_kehadiran/widgets/search_picker.dart';

import 'fakes/fake_auth_service.dart';
import 'fakes/fake_class_service.dart';
import 'fakes/fake_teacher_service.dart';
import 'fakes/teacher_profiles.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

const _ali = Teacher(
  id: 'ali',
  title: 'Mr.',
  name: 'Ali Contoh',
  classIds: ['4-cemerlang'],
);
const _tan = Teacher(id: 'tan', title: 'Ms.', name: 'Tan Contoh');
const _cemerlang = SchoolClass(
  id: '4-cemerlang',
  name: '4 Cemerlang',
  teacherId: 'ali',
);
const _bijak = SchoolClass(id: '5-bijak', name: '5 Bijak');

typedef _Services = ({FakeClassService classes, FakeTeacherService teachers});

_Services _services({
  List<Teacher> teachers = const [_ali, _tan],
  List<SchoolClass> classes = const [_cemerlang, _bijak],
}) {
  final classService = FakeClassService(classes: classes);
  return (
    classes: classService,
    teachers: FakeTeacherService(classes: classService, teachers: teachers),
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
        home: const TeacherAssignmentScreen(),
      ),
    ),
  );
  await tester.pump();
  return s;
}

final _teacherField = find.byKey(const Key('teacher-field'));
final _classField = find.byKey(const Key('class-field'));
final _submit = find.byKey(const Key('assignment-submit'));

Future<void> _visibleTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _pick(WidgetTester tester, Finder field, String option) async {
  await _visibleTap(tester, field);
  await tester.tap(find.text(option));
  await tester.pumpAndSettle();
}

Future<void> _chooseAction(WidgetTester tester, String label) async {
  await _visibleTap(tester, find.byKey(const Key('action-field')));
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

FilledButton _button(WidgetTester tester) =>
    tester.widget<FilledButton>(_submit);

/// Fills the form to assign [teacher] to [className].
Future<void> _fillAssign(
  WidgetTester tester,
  String teacher,
  String className,
) async {
  await _pick(tester, _teacherField, teacher);
  await _pick(tester, _classField, className);
  await _chooseAction(tester, 'Assign as class teacher');
}

Future<void> _confirm(WidgetTester tester, String action) async {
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

  testWidgets('shows the empty form with the sign-up note', (tester) async {
    await _pump(tester);
    expect(find.text('Attendance'), findsOneWidget);
    expect(find.text('Teacher assignment'), findsOneWidget);
    expect(find.text('Type in a teacher’s name or choose…'), findsOneWidget);
    expect(find.text('Type in a class name or choose…'), findsOneWidget);
    expect(find.text('Choose an action…'), findsOneWidget);
    expect(
      find.text('Teacher not listed? Ask them to sign up in the app first.'),
      findsOneWidget,
    );
    expect(find.text('Add Teacher'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Assign'), findsOneWidget);
    expect(_button(tester).onPressed, isNull);
  });

  testWidgets('the Action picker offers only assign and remove', (
    tester,
  ) async {
    await _pump(tester);
    await _visibleTap(tester, find.byKey(const Key('action-field')));
    expect(find.text('Assign as class teacher').last, findsOneWidget);
    expect(find.text('Remove class teacher').last, findsOneWidget);
    for (final unbuilt in ['Temporary', 'Substitute', 'Subtitute']) {
      expect(find.textContaining(unbuilt), findsNothing);
    }
  });

  group('teacher picker', () {
    testWidgets('lists teachers with their classes and searches by name', (
      tester,
    ) async {
      await _pump(tester);
      await _visibleTap(tester, _teacherField);
      expect(find.byType(SearchPickerPage<String>), findsOneWidget);
      expect(find.text('Choose a teacher'), findsOneWidget);
      expect(find.text('Mr. Ali Contoh'), findsOneWidget);
      expect(find.text('4 Cemerlang'), findsOneWidget);
      expect(find.text('Ms. Tan Contoh'), findsOneWidget);
      expect(find.text('No classes'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('picker-search')), 'TAN');
      await tester.pump();
      expect(find.text('Mr. Ali Contoh'), findsNothing);
      await tester.tap(find.text('Ms. Tan Contoh'));
      await tester.pumpAndSettle();

      expect(find.byType(SearchPickerPage<String>), findsNothing);
      expect(
        find.descendant(
          of: _teacherField,
          matching: find.text('Ms. Tan Contoh'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('says when nothing matches and when nobody signed up', (
      tester,
    ) async {
      await _pump(tester);
      await _visibleTap(tester, _teacherField);
      await tester.enterText(find.byKey(const Key('picker-search')), 'zzz');
      await tester.pump();
      expect(find.text('No match for “zzz”.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, _services(teachers: const []));
      await _visibleTap(tester, _teacherField);
      expect(find.text('No teachers have signed up yet.'), findsOneWidget);
    });

    testWidgets('closing the picker keeps the earlier choice', (tester) async {
      await _pump(tester);
      await _pick(tester, _teacherField, 'Mr. Ali Contoh');
      await _visibleTap(tester, _teacherField);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: _teacherField,
          matching: find.text('Mr. Ali Contoh'),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('the class picker shows each class teacher', (tester) async {
    await _pump(tester);
    await _visibleTap(tester, _classField);
    expect(find.text('Choose a class'), findsOneWidget);
    expect(find.text('Class teacher: Mr. Ali Contoh'), findsOneWidget);
    expect(find.text('No class teacher'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('picker-search')), 'bij');
    await tester.pump();
    expect(find.text('4 Cemerlang'), findsNothing);
    expect(find.text('5 Bijak'), findsOneWidget);
  });

  group('the button', () {
    testWidgets('enables only once teacher, class and action are chosen', (
      tester,
    ) async {
      await _pump(tester);
      await _pick(tester, _teacherField, 'Ms. Tan Contoh');
      expect(_button(tester).onPressed, isNull);
      await _pick(tester, _classField, '5 Bijak');
      expect(_button(tester).onPressed, isNull);
      await _chooseAction(tester, 'Assign as class teacher');
      expect(_button(tester).onPressed, isNotNull);
    });

    testWidgets('stays disabled when the teacher already has the class', (
      tester,
    ) async {
      await _pump(tester);
      await _fillAssign(tester, 'Mr. Ali Contoh', '4 Cemerlang');
      expect(_button(tester).onPressed, isNull);
      expect(
        find.text(
          'Mr. Ali Contoh is already the class teacher of 4 Cemerlang.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('becomes Remove, and Remove needs only a class with a teacher', (
      tester,
    ) async {
      await _pump(tester);
      await _chooseAction(tester, 'Remove class teacher');
      expect(find.widgetWithText(FilledButton, 'Remove'), findsOneWidget);
      // The class's own teacher is the one removed.
      expect(_teacherField, findsNothing);

      await _pick(tester, _classField, '5 Bijak');
      expect(_button(tester).onPressed, isNull);
      expect(
        find.text('5 Bijak has no class teacher to remove.'),
        findsOneWidget,
      );

      await _pick(tester, _classField, '4 Cemerlang');
      expect(_button(tester).onPressed, isNotNull);
      expect(
        find.text(
          'Mr. Ali Contoh will no longer be the class teacher of 4 Cemerlang.',
        ),
        findsOneWidget,
      );
    });
  });

  group('saving', () {
    testWidgets('assigns a class with no teacher after confirming', (
      tester,
    ) async {
      final s = await _pump(tester);
      await _fillAssign(tester, 'Ms. Tan Contoh', '5 Bijak');
      await _visibleTap(tester, _submit);
      expect(find.text('Assign class teacher?'), findsOneWidget);
      expect(
        find.text('Assign Ms. Tan Contoh as class teacher of 5 Bijak?'),
        findsOneWidget,
      );
      await _confirm(tester, 'Assign');

      expect(s.teachers.assigned, [('5-bijak', 'tan')]);
      expect(s.classes['5-bijak']!.teacherId, 'tan');
      expect(
        find.text('Ms. Tan Contoh is now the class teacher of 5 Bijak.'),
        findsOneWidget,
      );
      // The form starts again.
      expect(find.text('Type in a teacher’s name or choose…'), findsOneWidget);
      expect(find.text('Type in a class name or choose…'), findsOneWidget);
      expect(find.text('Choose an action…'), findsOneWidget);
      expect(_button(tester).onPressed, isNull);
    });

    testWidgets('names the current teacher before replacing them', (
      tester,
    ) async {
      final s = await _pump(tester);
      await _fillAssign(tester, 'Ms. Tan Contoh', '4 Cemerlang');
      await _visibleTap(tester, _submit);
      expect(find.text('Replace class teacher?'), findsOneWidget);
      expect(
        find.text(
          '4 Cemerlang is currently assigned to Mr. Ali Contoh. '
          'Replace with Ms. Tan Contoh?',
        ),
        findsOneWidget,
      );
      await _confirm(tester, 'Replace');

      expect(s.classes['4-cemerlang']!.teacherId, 'tan');
      expect(s.teachers['tan']!.classIds, ['4-cemerlang']);
      // The previous teacher loses the class.
      expect(s.teachers['ali']!.classIds, isEmpty);
    });

    testWidgets('cancelling saves nothing and keeps the form', (tester) async {
      final s = await _pump(tester);
      await _fillAssign(tester, 'Ms. Tan Contoh', '4 Cemerlang');
      await _visibleTap(tester, _submit);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(s.teachers.assigned, isEmpty);
      expect(s.classes['4-cemerlang']!.teacherId, 'ali');
      expect(_button(tester).onPressed, isNotNull);
    });

    testWidgets('removes the class teacher after confirming', (tester) async {
      final s = await _pump(tester);
      await _chooseAction(tester, 'Remove class teacher');
      await _pick(tester, _classField, '4 Cemerlang');
      await _visibleTap(tester, _submit);
      expect(find.text('Remove class teacher?'), findsOneWidget);
      expect(
        find.text(
          'Remove Mr. Ali Contoh as class teacher of 4 Cemerlang? '
          'The class will have no class teacher.',
        ),
        findsOneWidget,
      );
      await _confirm(tester, 'Remove');

      expect(s.teachers.removed, ['4-cemerlang']);
      expect(s.classes['4-cemerlang']!.teacherId, isNull);
      expect(s.teachers['ali']!.classIds, isEmpty);
      expect(
        find.text('4 Cemerlang no longer has a class teacher.'),
        findsOneWidget,
      );
    });

    testWidgets('shows a busy button while saving', (tester) async {
      final s = _services();
      s.teachers.writeGate = Completer();
      await _pump(tester, s);
      await _fillAssign(tester, 'Ms. Tan Contoh', '5 Bijak');
      await _visibleTap(tester, _submit);
      await tester.tap(find.widgetWithText(FilledButton, 'Assign').last);
      await tester.pump();
      expect(_button(tester).onPressed, isNull);
      expect(find.bySemanticsLabel('Saving'), findsOneWidget);

      s.teachers.writeGate!.complete();
      await tester.pumpAndSettle();
      expect(s.teachers.assigned, [('5-bijak', 'tan')]);
    });

    testWidgets('a failed save says why and keeps the form', (tester) async {
      final s = _services();
      s.teachers.writeError = 'unavailable';
      await _pump(tester, s);
      await _fillAssign(tester, 'Ms. Tan Contoh', '5 Bijak');
      await _visibleTap(tester, _submit);
      await _confirm(tester, 'Assign');
      expect(
        find.text('Couldn’t save. Check your connection and try again.'),
        findsOneWidget,
      );
      expect(_button(tester).onPressed, isNotNull);

      s.teachers.writeError = AssignmentException.teacherGone;
      await tester.pumpAndSettle(const Duration(seconds: 10));
      await _visibleTap(tester, _submit);
      await _confirm(tester, 'Assign');
      expect(
        find.text(AssignmentException.teacherGone.message),
        findsOneWidget,
      );
    });
  });

  testWidgets('follows changes made elsewhere', (tester) async {
    final s = await _pump(tester);
    await _fillAssign(tester, 'Ms. Tan Contoh', '5 Bijak');
    // Another admin assigns the class first.
    await s.teachers.assignClassTeacher(classId: '5-bijak', teacherId: 'tan');
    await tester.pumpAndSettle();
    expect(_button(tester).onPressed, isNull);
    expect(
      find.text('Ms. Tan Contoh is already the class teacher of 5 Bijak.'),
      findsOneWidget,
    );
  });

  group('loading', () {
    testWidgets('shows a spinner until teachers and classes arrive', (
      tester,
    ) async {
      final s = _services();
      s.teachers.loading = true;
      await _pump(tester, s);
      expect(
        find.bySemanticsLabel('Loading teachers and classes'),
        findsOneWidget,
      );
      expect(_submit, findsNothing);
    });

    testWidgets('shows an error with a working retry', (tester) async {
      final s = _services();
      s.classes.watchError = 'offline';
      await _pump(tester, s);
      expect(find.text('Couldn’t load teachers and classes.'), findsOneWidget);

      s.classes.watchError = null;
      await tester.tap(find.widgetWithText(TextButton, 'Try again'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Teacher assignment'), findsOneWidget);
    });
  });

  group('accessibility', () {
    testWidgets('fields are announced with their label and value', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      expect(
        tester.getSemantics(_teacherField),
        isSemantics(
          label: 'Teacher',
          value: 'Not chosen',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await _pick(tester, _teacherField, 'Mr. Ali Contoh');
      expect(
        tester.getSemantics(_teacherField),
        isSemantics(label: 'Teacher', value: 'Mr. Ali Contoh, 4 Cemerlang'),
      );
      semantics.dispose();
    });

    testWidgets('the confirm dialog names itself and holds the focus', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      await _fillAssign(tester, 'Ms. Tan Contoh', '4 Cemerlang');
      await _visibleTap(tester, _submit);
      expect(
        find.semantics.byPredicate(
          (node) =>
              node.flagsCollection.scopesRoute &&
              node.flagsCollection.namesRoute,
        ),
        findsOne,
      );
      expect(find.bySemanticsLabel('Replace class teacher?'), findsOneWidget);
      // The screen behind is hidden from screen readers.
      expect(find.semantics.byLabel('Teacher assignment'), findsNothing);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });

    testWidgets('meets tap target, label and contrast guidelines', (
      tester,
    ) async {
      await _pump(tester);
      await _fillAssign(tester, 'Ms. Tan Contoh', '4 Cemerlang');
      for (final field in [_teacherField, _classField, _submit]) {
        expect(tester.getSize(field).height, greaterThanOrEqualTo(48));
      }
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await _visibleTap(tester, _classField);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });

    for (final size in phoneSizes) {
      for (final scale in textScales) {
        testWidgets('no overflow at $size, text x$scale', (tester) async {
          setScreen(tester, size, textScale: scale);
          await _pump(tester);
          await _fillAssign(tester, 'Ms. Tan Contoh', '4 Cemerlang');
          await tester.ensureVisible(find.byKey(const Key('action-field')));
          await tester.pumpAndSettle();
          expect(_submit.hitTestable(), findsOneWidget);
          // The chosen action is shown in full, not cut off.
          final action = find.descendant(
            of: find.byKey(const Key('action-field')),
            matching: find.text('Assign as class teacher'),
          );
          final shown = tester.getRect(action);
          final field = tester.getRect(find.byKey(const Key('action-field')));
          expect(field.top, lessThanOrEqualTo(shown.top));
          expect(field.bottom, greaterThanOrEqualTo(shown.bottom));
          final painter = TextPainter(
            text: TextSpan(
              text: 'Assign as class teacher',
              style: tester.widget<Text>(action).style,
            ),
            textScaler: TextScaler.linear(scale),
            textDirection: TextDirection.ltr,
          )..layout(maxWidth: shown.width);
          expect(shown.height, greaterThanOrEqualTo(painter.height - 1));
          painter.dispose();

          await _visibleTap(tester, _teacherField);
          expect(find.text('Mr. Ali Contoh'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('the teacher home reacts to an assignment', (tester) async {
    // One set of users behind both the admin's teacher service and the
    // teacher's profile, as users/{uid} is shared in Firestore.
    final s = _services(
      teachers: const [
        _ali,
        Teacher(id: 'teacher-1', title: 'Ms.', name: 'Aina Contoh'),
      ],
    );
    await pumpApp(
      tester,
      FakeAuthService.signedIn(),
      profiles: TeacherProfiles(s.teachers),
    );
    await tester.pumpAndSettle();
    expect(find.text('No classes assigned yet'), findsOneWidget);

    await s.teachers.assignClassTeacher(
      classId: '5-bijak',
      teacherId: 'teacher-1',
    );
    await tester.pumpAndSettle();
    expect(find.text('No classes assigned yet'), findsNothing);
    expect(find.text('Take Attendance'), findsOneWidget);

    await s.teachers.removeClassTeacher('5-bijak');
    await tester.pumpAndSettle();
    expect(find.text('No classes assigned yet'), findsOneWidget);
  });
}
