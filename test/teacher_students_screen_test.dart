import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/screens/teacher/students_screen.dart';
import 'package:sts_kehadiran/services/my_classes_service.dart';
import 'package:sts_kehadiran/services/student_service.dart';
import 'package:sts_kehadiran/widgets/class_dropdown.dart';

import 'fakes/fake_class_service.dart';
import 'fakes/fake_my_classes_service.dart';
import 'fakes/fake_student_service.dart';
import 'helpers/admin_test_app.dart';

const _teacher = 'teacher-test';
const _schoolClass = SchoolClass(
  id: 'class-1',
  name: '4 Cerdik',
  teacherId: _teacher,
);

const _otherClass = SchoolClass(
  id: 'class-2',
  name: '5 Mesra',
  teacherId: _teacher,
);

Future<(FakeClassService, FakeStudentService)> _pump(
  WidgetTester tester, {
  List<SchoolClass> mine = const [_schoolClass],
}) async {
  final classes = FakeClassService(classes: mine);
  final students = FakeStudentService(
    classes: classes,
    currentUid: () => _teacher,
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<MyClassesService>.value(
          value: FakeMyClassesService(
            classes: classes,
            currentUid: () => _teacher,
          ),
        ),
        Provider<StudentService>.value(value: students),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const StudentsScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return (classes, students);
}

void main() {
  setUpAll(loadTestFont);

  testWidgets('the Class dropdown starts 24 below the title bar', (
    tester,
  ) async {
    await _pump(tester);
    final bar = tester.getBottomLeft(find.byType(AppBar)).dy;
    final dropdown = tester.getTopLeft(find.byType(ClassDropdown)).dy;
    expect(dropdown - bar, 24);
  });

  testWidgets('rejects a blank student name', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Add student'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(1), 'Parent Name');
    await tester.enterText(find.byType(TextFormField).at(2), '012-345 6789');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Enter the student name.'), findsOneWidget);
  });

  testWidgets('normalizes the emergency phone when a student is saved', (
    tester,
  ) async {
    final (classes, _) = await _pump(tester);
    await tester.tap(find.text('Add student'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'New Student');
    await tester.enterText(find.byType(TextFormField).at(1), 'Parent Name');
    await tester.enterText(find.byType(TextFormField).at(2), '012-345 6789');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(classes.student('new-student-1')?.guardianPhone, '+60123456789');
  });

  group('when an admin removes the chosen class', () {
    testWidgets('switches to the teacher’s next class', (tester) async {
      final (classes, _) = await _pump(
        tester,
        mine: const [_schoolClass, _otherClass],
      );
      expect(
        tester.widget<ClassDropdown>(find.byType(ClassDropdown)).selectedId,
        'class-1',
      );

      classes.putClass(const SchoolClass(id: 'class-1', name: '4 Cerdik'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        tester.widget<ClassDropdown>(find.byType(ClassDropdown)).selectedId,
        'class-2',
      );
      expect(find.text('5 Mesra'), findsOneWidget);
      expect(find.text('Add student'), findsOneWidget);
    });

    testWidgets('hides Add student once no class is left', (tester) async {
      final (classes, _) = await _pump(tester);
      expect(find.text('Add student'), findsOneWidget);

      classes.putClass(const SchoolClass(id: 'class-1', name: '4 Cerdik'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('No classes assigned yet.'), findsOneWidget);
      expect(find.text('Add student'), findsNothing);
    });
  });
}
