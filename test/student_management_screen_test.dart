import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/models/teacher.dart';
import 'package:sts_kehadiran/screens/admin/student_management_screen.dart';
import 'package:sts_kehadiran/screens/shared/student_details_screen.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/school_admin_service.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';
import 'package:sts_kehadiran/widgets/search_picker.dart';

import 'fakes/fake_class_service.dart';
import 'fakes/fake_school_admin_service.dart';
import 'fakes/fake_teacher_service.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

const _ali = Teacher(
  id: 'ali',
  title: 'Mr.',
  name: 'Ali',
  classIds: ['4-cemerlang'],
);

// Given out of order: the picker lists them by name.
const _classes = [
  SchoolClass(id: '5-bijak', name: '5 Bijak'),
  SchoolClass(id: '4-cemerlang', name: '4 Cemerlang', teacherId: 'ali'),
  SchoolClass(id: '1-amanah', name: '1 Amanah'),
  SchoolClass(id: '2-setia', name: '2 Setia'),
];

/// 4 Cemerlang as in design 5_myStudents, given out of order, with one
/// archived student who must not be listed.
const _cemerlang = [
  Student(
    id: 'c1',
    name: 'Dewi Anggraini binti Kamal',
    classId: '4-cemerlang',
    guardianName: 'Kamal bin Yusof',
    guardianPhone: '+60120000101',
  ),
  Student(id: 'c2', name: 'Chong Jia Hao', classId: '4-cemerlang'),
  Student(id: 'c3', name: 'amirul Hakim bin Zainal', classId: '4-cemerlang'),
  Student(
    id: 'c4',
    name: 'Ahmad Faiz bin Abdul Rahman',
    classId: '4-cemerlang',
  ),
  Student(id: 'c5', name: 'Daniel Anak Jugah', classId: '4-cemerlang'),
  Student(id: 'c6', name: 'Fong Mei Yee', classId: '4-cemerlang'),
  Student(
    id: 'c7',
    name: 'Bella Tiong',
    classId: '4-cemerlang',
    status: StudentStatus.archived,
  ),
];

const _students = [
  ..._cemerlang,
  Student(id: 'b1', name: 'Gabriel Lee', classId: '5-bijak'),
  // 2 Setia has only a student who left.
  Student(
    id: 's1',
    name: 'Ivy Tiong',
    classId: '2-setia',
    status: StudentStatus.archived,
  ),
];

/// The names listed for 4 Cemerlang, in order.
const _cemerlangOrder = [
  'Ahmad Faiz bin Abdul Rahman',
  'amirul Hakim bin Zainal',
  'Chong Jia Hao',
  'Daniel Anak Jugah',
  'Dewi Anggraini binti Kamal',
  'Fong Mei Yee',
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
        home: const StudentManagementScreen(),
      ),
    ),
  );
  await tester.pump();
  return s;
}

final _field = find.byKey(const Key('student-class-field'));
final _list = find.byKey(const Key('student-list'));
final _count = find.byKey(const Key('student-count'));

Future<void> _choose(WidgetTester tester, String className) async {
  await tester.tap(_field);
  await tester.pumpAndSettle();
  await tester.tap(find.text(className));
  await tester.pumpAndSettle();
}

/// The texts of [finder]'s matches, top to bottom.
List<String> _namesInOrder(WidgetTester tester, Iterable<String> names) {
  final shown = [
    for (final name in names)
      if (find.text(name).evaluate().isNotEmpty) name,
  ];
  return shown..sort(
    (a, b) => tester
        .getTopLeft(find.text(a))
        .dy
        .compareTo(tester.getTopLeft(find.text(b)).dy),
  );
}

void main() {
  setUpAll(loadTestFont);

  testWidgets('asks for a class before showing students', (tester) async {
    await _pump(tester);
    expect(find.text('Student List'), findsOneWidget);
    expect(find.text('Select Class'), findsOneWidget);
    expect(find.text('Choose a class to see its students.'), findsOneWidget);
    expect(_list, findsNothing);
    expect(find.text('Student list'), findsNothing);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('has no Transfer button: transfer is on the Classes menu', (
    tester,
  ) async {
    await _pump(tester);
    await _choose(tester, '4 Cemerlang');
    expect(find.byKey(const Key('open-transfer-student')), findsNothing);
    expect(find.textContaining('Transfer'), findsNothing);
  });

  group('class picker', () {
    testWidgets('is the shared search picker, listing every class by name '
        'with its class teacher', (tester) async {
      await _pump(tester);
      await tester.tap(_field);
      await tester.pumpAndSettle();
      expect(find.byType(SearchPickerPage<String>), findsOneWidget);
      expect(find.text('Choose a class'), findsOneWidget);
      expect(_namesInOrder(tester, _classes.map((c) => c.name)), [
        '1 Amanah',
        '2 Setia',
        '4 Cemerlang',
        '5 Bijak',
      ]);
      expect(find.text('Class teacher: Mr. Ali'), findsOneWidget);
      expect(find.text('No class teacher'), findsNWidgets(3));

      await tester.enterText(find.byKey(const Key('picker-search')), 'cem');
      await tester.pump();
      expect(find.text('5 Bijak'), findsNothing);
      expect(find.text('4 Cemerlang'), findsOneWidget);
    });

    testWidgets('shows the chosen class and its teacher in the field', (
      tester,
    ) async {
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      expect(
        find.descendant(of: _field, matching: find.text('4 Cemerlang')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _field,
          matching: find.text('Class teacher: Mr. Ali'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('closing the picker keeps the chosen class', (tester) async {
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      await tester.tap(_field);
      await tester.pumpAndSettle();
      // The chosen class is marked.
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(_count, findsOneWidget);
      expect(find.text('Chong Jia Hao'), findsOneWidget);
    });

    testWidgets('choosing another class shows its students instead', (
      tester,
    ) async {
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      await _choose(tester, '5 Bijak');
      expect(find.text('Gabriel Lee'), findsOneWidget);
      expect(find.text('Chong Jia Hao'), findsNothing);
      expect(
        find.descendant(of: _field, matching: find.text('No class teacher')),
        findsOneWidget,
      );
    });
  });

  group('student list', () {
    testWidgets('lists active students A-Z, ignoring case', (tester) async {
      setScreen(tester, const Size(412, 915));
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      expect(find.text('Student list'), findsOneWidget);
      expect(_namesInOrder(tester, _cemerlangOrder), _cemerlangOrder);
      // Archived students are not listed.
      expect(find.text('Bella Tiong'), findsNothing);
    });

    testWidgets('lists students continuously without letter headings', (
      tester,
    ) async {
      setScreen(tester, const Size(412, 915));
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      double top(String key) => tester.getTopLeft(find.byKey(Key(key))).dy;
      for (final letter in ['A', 'C', 'D', 'F']) {
        expect(find.byKey(Key('letter-$letter')), findsNothing);
      }
      // No "B": Bella Tiong is archived.
      expect(find.byKey(const Key('letter-B')), findsNothing);
      const orderedIds = ['c4', 'c3', 'c2', 'c5', 'c1', 'c6'];
      for (var i = 0; i < orderedIds.length - 1; i++) {
        expect(
          top('student-${orderedIds[i]}'),
          lessThan(top('student-${orderedIds[i + 1]}')),
        );
      }
    });

    testWidgets('each row has a chevron', (tester) async {
      setScreen(tester, const Size(412, 915));
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      expect(
        find.descendant(
          of: _list,
          matching: find.byIcon(Icons.chevron_right_rounded),
        ),
        findsNWidgets(_cemerlangOrder.length),
      );
    });

    testWidgets('shows how many active students there are', (tester) async {
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      expect(
        tester.widget<Text>(_count).data,
        '${_cemerlangOrder.length} students',
      );
      await _choose(tester, '5 Bijak');
      expect(tester.widget<Text>(_count).data, '1 student');
    });

    testWidgets('a long class scrolls while the picker stays at the top', (
      tester,
    ) async {
      setScreen(tester, const Size(360, 640));
      final students = [
        for (var i = 0; i < 40; i++)
          Student(
            id: 'x$i',
            name: '${String.fromCharCode(65 + i % 26)} Student $i',
            classId: '5-bijak',
          ),
      ];
      await _pump(tester, _services(students: students));
      await _choose(tester, '5 Bijak');
      expect(tester.widget<Text>(_count).data, '40 students');
      final fieldTop = tester.getTopLeft(_field);
      await tester.drag(_list, const Offset(0, -10000));
      await tester.pumpAndSettle();
      expect(find.text('Z Student 25').hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(_field), fieldTop);
      expect(_field.hitTestable(), findsOneWidget);
    });

    testWidgets('updates live when a student is added or a class renamed', (
      tester,
    ) async {
      final s = await _pump(tester);
      await _choose(tester, '5 Bijak');
      s.classes.putStudent(
        const Student(id: 'b2', name: 'Alvin Jong', classId: '5-bijak'),
      );
      s.classes.putClass(const SchoolClass(id: '5-bijak', name: '5 Bestari'));
      await tester.pumpAndSettle();
      expect(find.text('Alvin Jong'), findsOneWidget);
      expect(tester.widget<Text>(_count).data, '2 students');
      expect(
        find.descendant(of: _field, matching: find.text('5 Bestari')),
        findsOneWidget,
      );
    });
  });

  group('details', () {
    testWidgets('tapping a student opens their details; back returns', (
      tester,
    ) async {
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      await tester.tap(find.text('Dewi Anggraini binti Kamal'));
      await tester.pumpAndSettle();

      expect(find.byType(StudentDetailsScreen), findsOneWidget);
      expect(find.text('Student Details'), findsOneWidget);
      expect(find.text('4 Cemerlang'), findsOneWidget);
      expect(find.text('Kamal bin Yusof'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(StudentDetailsScreen), findsNothing);
      expect(
        find.descendant(of: _field, matching: find.text('4 Cemerlang')),
        findsOneWidget,
      );
      expect(find.text('Dewi Anggraini binti Kamal'), findsOneWidget);
    });

    testWidgets('editing a student updates their details and the list', (
      tester,
    ) async {
      final s = await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      await tester.tap(find.text('Dewi Anggraini binti Kamal'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('student-form-name')),
        'Dewi Lestari',
      );
      await tester.enterText(
        find.byKey(const Key('student-form-phone')),
        '012-345 6789',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Student information saved.'), findsOneWidget);
      expect(find.text('Dewi Lestari'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Dewi Lestari'), findsOneWidget);
      expect(find.text('Dewi Anggraini binti Kamal'), findsNothing);
      final (kind, id) = s.admin.changes.single;
      expect(kind, 'update');
      expect(s.classes.student(id)!.guardianPhone, '+60123456789');
    });
  });

  group('states', () {
    testWidgets('loading classes', (tester) async {
      await _pump(tester, _services()..classes.loading = true);
      expect(find.bySemanticsLabel('Loading teachers and classes'), findsOne);
      expect(_field, findsNothing);
    });

    testWidgets('classes fail to load, then Retry recovers', (tester) async {
      final s = _services();
      s.classes.watchError = Exception('offline');
      await _pump(tester, s);
      expect(find.text('Couldn’t load teachers and classes.'), findsOneWidget);
      expect(_field, findsNothing);

      s.classes.watchError = null;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(find.text('Choose a class to see its students.'), findsOneWidget);
    });

    testWidgets('no classes yet: the picker is disabled', (tester) async {
      await _pump(tester, _services(classes: const []));
      expect(find.text('No classes yet.'), findsOneWidget);
      expect(find.text('Choose a class to see its students.'), findsNothing);
      await tester.tap(_field);
      await tester.pumpAndSettle();
      expect(find.byType(SearchPickerPage<String>), findsNothing);
    });

    testWidgets('loading students', (tester) async {
      final s = await _pump(tester);
      s.classes.loading = true;
      await tester.tap(_field);
      await tester.pumpAndSettle();
      await tester.tap(find.text('4 Cemerlang'));
      // Not pumpAndSettle: the spinner never settles.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.bySemanticsLabel('Loading students'), findsOneWidget);
      expect(_count, findsNothing);
    });

    testWidgets('students fail to load, then Retry recovers', (tester) async {
      final s = await _pump(tester);
      s.classes.watchError = Exception('offline');
      await _choose(tester, '4 Cemerlang');
      expect(
        find.text('Couldn’t load the students of 4 Cemerlang.'),
        findsOneWidget,
      );
      // The picker stays usable.
      expect(_field.hitTestable(), findsOneWidget);

      s.classes.watchError = null;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(find.text('Chong Jia Hao'), findsOneWidget);
    });

    for (final (className, why) in [
      ('1 Amanah', 'no students'),
      ('2 Setia', 'only archived students'),
    ]) {
      testWidgets('a class with $why says so', (tester) async {
        await _pump(tester);
        await _choose(tester, className);
        expect(find.text('No students in this class yet.'), findsOneWidget);
        expect(_count, findsNothing);
        expect(find.text('Ivy Tiong'), findsNothing);
      });
    }
  });

  group('accessibility', () {
    testWidgets('headings are marked as headings', (tester) async {
      final semantics = tester.ensureSemantics();
      setScreen(tester, const Size(412, 915));
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      for (final heading in ['Student list']) {
        expect(
          tester.getSemantics(
            find.descendant(of: _list, matching: find.text(heading)),
          ),
          isSemantics(label: heading, isHeader: true),
          reason: heading,
        );
      }
      for (final letter in ['A', 'C', 'D', 'F']) {
        expect(
          find.descendant(of: _list, matching: find.text(letter)),
          findsNothing,
        );
      }
      semantics.dispose();
    });

    testWidgets('each row is a button read as "<name>, open details", '
        'at least 48 dp tall', (tester) async {
      final semantics = tester.ensureSemantics();
      setScreen(tester, const Size(412, 915));
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      for (final name in _cemerlangOrder) {
        final row = find.bySemanticsLabel('$name, open details');
        expect(row, findsOneWidget, reason: name);
        expect(
          tester.getSemantics(row),
          isSemantics(isButton: true, hasTapAction: true),
        );
        expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
      }
      semantics.dispose();
    });

    testWidgets('the class field is announced with its value', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      await _choose(tester, '4 Cemerlang');
      expect(
        tester.getSemantics(_field),
        isSemantics(
          label: 'Select Class',
          value: '4 Cemerlang, Class teacher: Mr. Ali',
          isButton: true,
        ),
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
        await _choose(tester, '4 Cemerlang');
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
          final students = [
            for (var i = 0; i < 32; i++)
              Student(
                id: 'x$i',
                name:
                    '${String.fromCharCode(65 + i % 26)}ishah Nur Qistina '
                    'Balqis binti Wan Azlan Shah $i',
                classId: '4-cemerlang',
              ),
          ];
          await _pump(tester, _services(students: students));
          expect(tester.takeException(), isNull);
          await _choose(tester, '4 Cemerlang');
          expect(tester.takeException(), isNull);
          await tester.drag(_list, const Offset(0, -20000));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(_field.hitTestable(), findsOneWidget);
        });
      }
    }

    testWidgets('state messages fit at 360x640 with text x2', (tester) async {
      setScreen(tester, const Size(360, 640), textScale: 2);
      final s = await _pump(tester);
      expect(find.text('Choose a class to see its students.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      s.classes.watchError = Exception('offline');
      await _choose(tester, '4 Cemerlang');
      expect(find.text('Try again'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
