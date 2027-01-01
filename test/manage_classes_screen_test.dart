import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/models/teacher.dart';
import 'package:sts_kehadiran/screens/admin/class_detail_screen.dart';
import 'package:sts_kehadiran/screens/admin/manage_classes_screen.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/school_admin_service.dart';
import 'package:sts_kehadiran/services/teacher_exceptions.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';

import 'fakes/fake_class_service.dart';
import 'fakes/fake_school_admin_service.dart';
import 'fakes/fake_teacher_service.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

const _ali = Teacher(
  id: 'ali',
  title: 'Mr.',
  name: 'Ali',
  classIds: ['5-bijak'],
);

// Given out of order: the list shows them by name.
const _classes = [
  SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 'ali'),
  SchoolClass(id: '1-amanah', name: '1 Amanah'),
];

const _students = [
  Student(id: 'b1', name: 'Aisyah binti Kamal', classId: '5-bijak'),
  Student(id: 'b2', name: 'Chong Wei Jie', classId: '5-bijak'),
  // Archived students are not counted.
  Student(
    id: 'b3',
    name: 'Bella Tiong',
    classId: '5-bijak',
    status: StudentStatus.archived,
  ),
];

typedef _Services = ({
  FakeClassService classes,
  FakeTeacherService teachers,
  FakeSchoolAdminService admin,
});

_Services _services({
  List<SchoolClass> classes = _classes,
  List<Student> students = _students,
}) {
  final classService = FakeClassService(classes: classes, students: students);
  return (
    classes: classService,
    teachers: FakeTeacherService(classes: classService, teachers: [_ali]),
    admin: fakeSchoolAdmin(classService),
  );
}

Future<_Services> _pump(WidgetTester tester, [_Services? services]) async {
  final s = services ?? _services();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ClassService>.value(value: s.classes),
        Provider<TeacherService>.value(value: s.teachers),
        Provider<SchoolAdminService>.value(value: s.admin),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const ManageClassesScreen(),
      ),
    ),
  );
  await tester.pump();
  return s;
}

final _list = find.byKey(const Key('manage-classes-list'));
final _addClass = find.byKey(const Key('add-class'));
final _nameField = find.byKey(const Key('class-name-field'));
final _save = find.byKey(const Key('class-name-save'));

Finder _row(String id) => find.byKey(Key('class-$id'));

/// Opens the dialog with [open], types [name] and saves.
Future<void> _submitName(WidgetTester tester, Finder open, String name) async {
  await tester.tap(open);
  await tester.pumpAndSettle();
  await tester.enterText(_nameField, name);
  await tester.tap(_save);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadTestFont);

  testWidgets('deleting an empty class goes back to the list without it', (
    tester,
  ) async {
    final s = await _pump(tester);
    await tester.tap(_row('1-amanah'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-class')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();
    expect(find.byType(ClassDetailScreen), findsNothing);
    expect(find.text('Class deleted.'), findsOneWidget);
    expect(_row('1-amanah'), findsNothing);
    expect(_row('5-bijak'), findsOneWidget);
    expect(s.classes['1-amanah'], isNull);
  });

  testWidgets('lists every class by name with its class teacher and '
      'active students', (tester) async {
    await _pump(tester);
    // The title bar only: no heading repeats it under the bar.
    expect(find.text('Manage Classes'), findsOneWidget);
    expect(
      tester.getTopLeft(_row('1-amanah')).dy,
      lessThan(tester.getTopLeft(_row('5-bijak')).dy),
    );
    Finder inRow(String id, String text) =>
        find.descendant(of: _row(id), matching: find.text(text));
    expect(inRow('5-bijak', '5 Bijak'), findsOneWidget);
    expect(inRow('5-bijak', 'Class teacher: Mr. Ali'), findsOneWidget);
    expect(inRow('5-bijak', '2 students'), findsOneWidget);
    expect(inRow('1-amanah', 'No class teacher'), findsOneWidget);
    expect(inRow('1-amanah', '0 students'), findsOneWidget);
  });

  testWidgets('says when there are no classes yet', (tester) async {
    await _pump(tester, _services(classes: const [], students: const []));
    expect(find.text('No classes yet. Add your first class.'), findsOneWidget);
    expect(_addClass, findsOneWidget);
  });

  testWidgets('updates live when a student is added or a class renamed', (
    tester,
  ) async {
    final s = await _pump(tester);
    s.classes.putStudent(
      const Student(id: 'a1', name: 'Zara Sofea', classId: '1-amanah'),
    );
    s.classes.putClass(const SchoolClass(id: '1-amanah', name: '1 Bestari'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: _row('1-amanah'), matching: find.text('1 student')),
      findsOneWidget,
    );
    expect(find.text('1 Bestari'), findsOneWidget);
  });

  group('add class', () {
    testWidgets('adds a class with no class teacher', (tester) async {
      final s = await _pump(tester);
      await _submitName(tester, _addClass, '  6 Gemilang ');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Class added.'), findsOneWidget);
      final added = s.classes.classes.firstWhere((c) => c.name == '6 Gemilang');
      expect(added.teacherId, isNull);
      expect(s.admin.changes, [('addClass', added.id)]);
      expect(
        find.descendant(
          of: _row(added.id),
          matching: find.text('No class teacher'),
        ),
        findsOneWidget,
      );
    });

    for (final (name, message) in [
      ('', 'Please enter the class name.'),
      ('   ', 'Please enter the class name.'),
      ('A', 'Class name must be at least 2 characters.'),
      ('x' * 31, 'Class name must be 30 characters or fewer.'),
      ('5 bijak', 'A class with this name already exists.'),
      (' 1 AMANAH ', 'A class with this name already exists.'),
    ]) {
      testWidgets('refuses "$name": $message', (tester) async {
        final s = await _pump(tester);
        await _submitName(tester, _addClass, name);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text(message), findsOneWidget);
        expect(s.admin.changes, isEmpty);
        expect(s.classes.classes, hasLength(2));
      });
    }

    testWidgets('a name the service refuses shows under the field', (
      tester,
    ) async {
      final s = await _pump(tester);
      s.admin.writeError = ClassValidationException(ClassNameProblem.duplicate);
      await _submitName(tester, _addClass, '6 Gemilang');
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.text('A class with this name already exists.'),
        findsOneWidget,
      );

      // Editing the name and trying again works once the service agrees.
      s.admin.writeError = null;
      await tester.enterText(_nameField, '6 Gemilang Baru');
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('6 Gemilang Baru'), findsOneWidget);
    });

    testWidgets('a failed save says so and keeps the dialog open', (
      tester,
    ) async {
      final s = await _pump(tester);
      s.admin.writeError = Exception('offline');
      await _submitName(tester, _addClass, '6 Gemilang');
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.text('Couldn’t save. Check your connection and try again.'),
        findsOneWidget,
      );
      expect(s.classes.classes, hasLength(2));
    });

    testWidgets('shows a spinner while saving', (tester) async {
      final s = await _pump(tester);
      s.admin.writeGate = Completer<void>();
      await tester.tap(_addClass);
      await tester.pumpAndSettle();
      await tester.enterText(_nameField, '6 Gemilang');
      await tester.tap(_save);
      await tester.pump();
      expect(find.bySemanticsLabel('Saving'), findsOneWidget);
      expect(tester.widget<FilledButton>(_save).onPressed, isNull);

      s.admin.writeGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('6 Gemilang'), findsOneWidget);
    });

    testWidgets('offline, says it will send later', (tester) async {
      final s = await _pump(tester);
      s.admin.offline = true;
      await _submitName(tester, _addClass, '6 Gemilang');
      expect(
        find.text("Saved offline - will send when you're back online"),
        findsOneWidget,
      );
    });

    testWidgets('Cancel adds nothing', (tester) async {
      final s = await _pump(tester);
      await tester.tap(_addClass);
      await tester.pumpAndSettle();
      await tester.enterText(_nameField, '6 Gemilang');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(s.admin.changes, isEmpty);
    });
  });

  group('rename class', () {
    final rename = find.byKey(const Key('rename-5-bijak'));

    testWidgets('starts from the current name', (tester) async {
      await _pump(tester);
      await tester.tap(rename);
      await tester.pumpAndSettle();
      expect(find.text('Rename class'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(_nameField).controller!.text,
        '5 Bijak',
      );
    });

    testWidgets('renames, keeping the class teacher', (tester) async {
      final s = await _pump(tester);
      await _submitName(tester, rename, '5 Bestari');
      expect(find.text('Class renamed.'), findsOneWidget);
      expect(s.classes['5-bijak'], isNotNull);
      expect(s.classes['5-bijak']!.name, '5 Bestari');
      expect(s.classes['5-bijak']!.teacherId, 'ali');
      expect(
        find.descendant(of: _row('5-bijak'), matching: find.text('5 Bestari')),
        findsOneWidget,
      );
    });

    testWidgets('may change only the case of its own name', (tester) async {
      final s = await _pump(tester);
      await _submitName(tester, rename, '5 BIJAK');
      expect(find.byType(AlertDialog), findsNothing);
      expect(s.classes['5-bijak']!.name, '5 BIJAK');
    });

    for (final (name, message) in [
      ('1 amanah', 'A class with this name already exists.'),
      ('B', 'Class name must be at least 2 characters.'),
      ('', 'Please enter the class name.'),
    ]) {
      testWidgets('refuses "$name": $message', (tester) async {
        final s = await _pump(tester);
        await _submitName(tester, rename, name);
        expect(find.text(message), findsOneWidget);
        expect(s.classes['5-bijak']!.name, '5 Bijak');
        expect(s.admin.changes, isEmpty);
      });
    }
  });

  testWidgets('tapping a class opens it; back returns', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('5 Bijak'));
    await tester.pumpAndSettle();
    expect(find.byType(ClassDetailScreen), findsOneWidget);
    expect(find.text('Aisyah binti Kamal'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(ClassDetailScreen), findsNothing);
    expect(_list, findsOneWidget);
  });

  testWidgets('the ">" button opens the class too', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('open-5-bijak')));
    await tester.pumpAndSettle();
    expect(find.byType(ClassDetailScreen), findsOneWidget);
    expect(find.text('Aisyah binti Kamal'), findsOneWidget);
  });

  group('states', () {
    testWidgets('loading', (tester) async {
      await _pump(tester, _services()..classes.loading = true);
      expect(find.bySemanticsLabel('Loading teachers and classes'), findsOne);
      expect(_addClass, findsNothing);
    });

    testWidgets('classes fail to load, then Retry recovers', (tester) async {
      final s = _services();
      s.classes.watchError = Exception('offline');
      await _pump(tester, s);
      expect(find.text('Couldn’t load teachers and classes.'), findsOneWidget);

      s.classes.watchError = null;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(find.text('5 Bijak'), findsOneWidget);
    });
  });

  group('accessibility', () {
    testWidgets('each class is a button of at least 48 dp, read with its '
        'teacher and students; rename buttons are labelled', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      final row = find.bySemanticsLabel(
        '5 Bijak, Class teacher: Mr. Ali, 2 students, open class',
      );
      expect(row, findsOneWidget);
      expect(
        tester.getSemantics(row),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
      expect(find.byTooltip('Rename 5 Bijak'), findsOneWidget);
      expect(find.byTooltip('Rename 1 Amanah'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the ">" button is named after its class', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      expect(find.byTooltip('Open 5 Bijak'), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(const Key('open-5-bijak'))),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(
        tester.getSize(find.byKey(const Key('open-5-bijak'))).height,
        greaterThanOrEqualTo(48),
      );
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
          final classes = [
            for (var i = 0; i < 20; i++)
              SchoolClass(
                id: 'c$i',
                name: 'Tingkatan $i Cemerlang Gemilang'.substring(0, 28),
                teacherId: i.isEven ? 'ali' : null,
              ),
          ];
          await _pump(tester, _services(classes: classes));
          expect(tester.takeException(), isNull);
          await tester.drag(_list, const Offset(0, -20000));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(_addClass.hitTestable(), findsOneWidget);
        });
      }
    }

    testWidgets('the dialog and its errors fit at 360x640 with text x2', (
      tester,
    ) async {
      setScreen(tester, const Size(360, 640), textScale: 2);
      await _pump(tester);
      await _submitName(tester, _addClass, 'x' * 31);
      expect(
        find.text('Class name must be 30 characters or fewer.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      expect(_save.hitTestable(), findsOneWidget);
    });

    testWidgets('the empty state fits at 360x640 with text x2', (tester) async {
      setScreen(tester, const Size(360, 640), textScale: 2);
      await _pump(tester, _services(classes: const [], students: const []));
      expect(
        find.text('No classes yet. Add your first class.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
