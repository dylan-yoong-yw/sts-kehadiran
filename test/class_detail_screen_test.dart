import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/models/teacher.dart';
import 'package:sts_kehadiran/screens/admin/class_detail_screen.dart';
import 'package:sts_kehadiran/screens/admin/teacher_assignment_screen.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/school_admin_service.dart';
import 'package:sts_kehadiran/services/teacher_exceptions.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';
import 'package:sts_kehadiran/widgets/student_form_dialog.dart';

import 'fakes/fake_attendance_service.dart';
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

const _classes = [
  SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 'ali'),
  SchoolClass(id: '1-amanah', name: '1 Amanah'),
];

/// Invented students with fake +60 numbers, given out of order.
const _students = [
  Student(
    id: 'b2',
    name: 'Chong Wei Jie',
    classId: '5-bijak',
    guardianName: 'Chong Kah Wai',
    guardianPhone: '+60120000002',
  ),
  Student(
    id: 'b1',
    name: 'Aisyah binti Kamal',
    classId: '5-bijak',
    guardianName: 'Kamal bin Yusof',
    guardianPhone: '+60120000001',
  ),
  Student(
    id: 'b3',
    name: 'Bella Tiong',
    classId: '5-bijak',
    guardianName: 'Tiong Hui Ling',
    guardianPhone: '+60120000003',
    status: StudentStatus.archived,
  ),
  Student(id: 'm1', name: 'Emily Chua', classId: '5-mesra'),
];

/// Classes load as usual; only the students can be held loading or fail.
class _StudentsControl extends FakeClassService {
  _StudentsControl({super.classes, super.students});

  bool studentsLoading = false;
  Object? studentsError;

  @override
  Stream<List<Student>> watchStudents(String classId) {
    final error = studentsError;
    if (error != null) return Stream.error(error);
    if (studentsLoading) return const Stream.empty();
    return super.watchStudents(classId);
  }
}

typedef _Services = ({
  _StudentsControl classes,
  FakeTeacherService teachers,
  FakeAttendanceService attendance,
  FakeSchoolAdminService admin,
});

_Services _services({List<Student> students = _students}) {
  final classService = _StudentsControl(classes: _classes, students: students);
  final teachers = FakeTeacherService(classes: classService, teachers: [_ali]);
  final attendance = fakeAttendance(const []);
  return (
    classes: classService,
    teachers: teachers,
    attendance: attendance,
    admin: fakeSchoolAdmin(
      classService,
      attendance: attendance,
      teachers: teachers,
    ),
  );
}

Future<_Services> _pump(
  WidgetTester tester, {
  String classId = '5-bijak',
  _Services? services,
}) async {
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
        home: ClassDetailScreen(classId: classId),
      ),
    ),
  );
  await tester.pump();
  return s;
}

final _list = find.byKey(const Key('class-detail-list'));
final _addStudent = find.byKey(const Key('add-student'));
final _showArchived = find.byKey(const Key('show-archived'));
final _nameField = find.byKey(const Key('student-form-name'));
final _guardianField = find.byKey(const Key('student-form-guardian'));
final _phoneField = find.byKey(const Key('student-form-phone'));
final _formSave = find.byKey(const Key('student-form-save'));

Future<void> _fillForm(
  WidgetTester tester, {
  required String name,
  required String guardian,
  required String phone,
}) async {
  await tester.enterText(_nameField, name);
  await tester.enterText(_guardianField, guardian);
  await tester.enterText(_phoneField, phone);
  await tester.tap(_formSave);
  await tester.pumpAndSettle();
}

Future<void> _tapAndConfirm(WidgetTester tester, Finder button) async {
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('confirm-archive')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadTestFont);

  testWidgets('shows the class, its class teacher and active students A-Z', (
    tester,
  ) async {
    setScreen(tester, const Size(412, 915));
    await _pump(tester);
    expect(find.text('Class Details'), findsOneWidget);
    expect(find.text('5 Bijak'), findsOneWidget);
    expect(find.text('Class teacher: Mr. Ali'), findsOneWidget);
    expect(find.text('Change class teacher'), findsOneWidget);
    expect(find.text('2 students'), findsOneWidget);
    expect(find.text('Guardian: Kamal bin Yusof'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Aisyah binti Kamal')).dy,
      lessThan(tester.getTopLeft(find.text('Chong Wei Jie')).dy),
    );
    expect(find.byKey(const Key('letter-A')), findsOneWidget);
    // Archived students and other classes' students are not listed.
    expect(find.text('Bella Tiong'), findsNothing);
    expect(find.text('Emily Chua'), findsNothing);
  });

  testWidgets('archived students show only when asked', (tester) async {
    setScreen(tester, const Size(412, 915));
    await _pump(tester);
    await tester.tap(_showArchived);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('archived-heading')), findsOneWidget);
    expect(find.text('Bella Tiong'), findsOneWidget);
    expect(find.byTooltip('Restore Bella Tiong'), findsOneWidget);

    await tester.tap(_showArchived);
    await tester.pumpAndSettle();
    expect(find.text('Bella Tiong'), findsNothing);
  });

  testWidgets('past students show with the archived ones, read-only', (
    tester,
  ) async {
    setScreen(tester, const Size(412, 915));
    await _pump(
      tester,
      services: _services(
        students: const [
          ..._students,
          Student(
            id: 'b9',
            name: 'Gopal Raj',
            classId: '5-bijak',
            guardianName: 'Raj Kumar',
            status: StudentStatus.pastStudent,
          ),
        ],
      ),
    );
    expect(find.text('2 students'), findsOneWidget);
    expect(find.text('Gopal Raj'), findsNothing);

    await tester.tap(_showArchived);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Gopal Raj'),
      200,
      scrollable: find.descendant(of: _list, matching: find.byType(Scrollable)),
    );
    expect(find.byKey(const Key('past-heading')), findsOneWidget);
    expect(find.text('Guardian: Raj Kumar'), findsOneWidget);
    for (final action in ['archive', 'restore', 'delete']) {
      expect(find.byKey(Key('$action-b9')), findsNothing);
    }
    await tester.tap(find.text('Gopal Raj'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(StudentFormDialog), findsNothing);
  });

  testWidgets('a class with no students or class teacher says so', (
    tester,
  ) async {
    await _pump(tester, classId: '1-amanah');
    expect(find.text('No class teacher'), findsOneWidget);
    expect(find.text('Assign class teacher'), findsOneWidget);
    expect(find.text('No students in this class yet.'), findsOneWidget);
    await tester.tap(_showArchived);
    await tester.pumpAndSettle();
    expect(find.text('No archived students.'), findsOneWidget);
  });

  group('add student', () {
    testWidgets('uses the shared student form', (tester) async {
      await _pump(tester);
      await tester.tap(_addStudent);
      await tester.pumpAndSettle();
      expect(find.byType(StudentFormDialog), findsOneWidget);
      expect(find.text('Add student'), findsWidgets);
      expect(find.text('Emergency phone'), findsOneWidget);
    });

    testWidgets('adds an active student with the phone as +60', (tester) async {
      final s = await _pump(tester);
      await tester.tap(_addStudent);
      await tester.pumpAndSettle();
      await _fillForm(
        tester,
        name: ' Zara Sofea ',
        guardian: 'Johari bin Talib',
        phone: '012-345 6789',
      );
      expect(find.byType(StudentFormDialog), findsNothing);
      expect(find.text('Student saved.'), findsOneWidget);
      final added = s.classes.student(s.admin.changes.single.$2)!;
      expect(added.name, 'Zara Sofea');
      expect(added.classId, '5-bijak');
      expect(added.guardianPhone, '+60123456789');
      expect(added.status, StudentStatus.active);
      expect(added.updatedBy, testAdminUid);
      expect(find.text('Zara Sofea'), findsOneWidget);
      expect(find.text('3 students'), findsOneWidget);
    });

    testWidgets('an empty field is refused in the form', (tester) async {
      final s = await _pump(tester);
      await tester.tap(_addStudent);
      await tester.pumpAndSettle();
      await _fillForm(tester, name: '', guardian: 'Johari', phone: '0123');
      expect(find.text('Enter the student name.'), findsOneWidget);
      expect(s.admin.changes, isEmpty);
    });

    testWidgets('a phone that is not Malaysian is refused by the service', (
      tester,
    ) async {
      final s = await _pump(tester);
      await tester.tap(_addStudent);
      await tester.pumpAndSettle();
      await _fillForm(
        tester,
        name: 'Zara Sofea',
        guardian: 'Johari bin Talib',
        phone: '12345',
      );
      // The form stays open and says why.
      expect(find.byType(StudentFormDialog), findsOneWidget);
      expect(
        find.textContaining(
          'Please enter a Malaysian phone number, e.g. 012-345 6789.',
        ),
        findsOneWidget,
      );
      expect(s.admin.changes, isEmpty);
    });

    testWidgets('a failed save keeps the form open', (tester) async {
      final s = await _pump(tester);
      s.admin.writeError = Exception('offline');
      await tester.tap(_addStudent);
      await tester.pumpAndSettle();
      await _fillForm(
        tester,
        name: 'Zara Sofea',
        guardian: 'Johari bin Talib',
        phone: '0123456789',
      );
      expect(find.byType(StudentFormDialog), findsOneWidget);
      expect(
        find.text('Could not save student: Exception: offline'),
        findsOneWidget,
      );
    });

    testWidgets('offline, says it will send later', (tester) async {
      final s = await _pump(tester);
      s.admin.offline = true;
      await tester.tap(_addStudent);
      await tester.pumpAndSettle();
      await _fillForm(
        tester,
        name: 'Zara Sofea',
        guardian: 'Johari bin Talib',
        phone: '0123456789',
      );
      expect(
        find.text("Saved offline - will send when you're back online"),
        findsOneWidget,
      );
    });
  });

  testWidgets('tapping a student edits them, keeping their class', (
    tester,
  ) async {
    final s = await _pump(tester);
    await tester.tap(find.text('Aisyah binti Kamal'));
    await tester.pumpAndSettle();
    expect(find.text('Edit student'), findsOneWidget);
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: _nameField,
              matching: find.byType(EditableText),
            ),
          )
          .controller
          .text,
      'Aisyah binti Kamal',
    );
    await _fillForm(
      tester,
      name: 'Aisyah binti Kamal Ariff',
      guardian: 'Kamal bin Yusof',
      phone: '+60 19-876 5432',
    );
    expect(find.text('Student saved.'), findsOneWidget);
    final student = s.classes.student('b1')!;
    expect(student.name, 'Aisyah binti Kamal Ariff');
    expect(student.guardianPhone, '+60198765432');
    expect(student.classId, '5-bijak');
    expect(s.admin.changes, [('update', 'b1')]);
    expect(find.text('Aisyah binti Kamal Ariff'), findsOneWidget);
  });

  group('archive and restore', () {
    final archiveAisyah = find.byKey(const Key('archive-b1'));

    testWidgets('Cancel keeps the student', (tester) async {
      final s = await _pump(tester);
      await tester.tap(archiveAisyah);
      await tester.pumpAndSettle();
      expect(find.text('Archive student?'), findsOneWidget);
      expect(
        find.text(
          'Aisyah binti Kamal will no longer appear in new attendance '
          'registers.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(s.admin.changes, isEmpty);
      expect(find.text('Aisyah binti Kamal'), findsOneWidget);
    });

    testWidgets('archiving moves the student to the archived list', (
      tester,
    ) async {
      setScreen(tester, const Size(412, 915));
      final s = await _pump(tester);
      await _tapAndConfirm(tester, archiveAisyah);
      expect(find.text('Student archived.'), findsOneWidget);
      expect(s.classes.student('b1')!.status, StudentStatus.archived);
      expect(find.text('Aisyah binti Kamal'), findsNothing);
      expect(find.text('1 student'), findsOneWidget);

      await tester.tap(_showArchived);
      await tester.pumpAndSettle();
      expect(find.text('Aisyah binti Kamal'), findsOneWidget);
      expect(find.byTooltip('Restore Aisyah binti Kamal'), findsOneWidget);
    });

    testWidgets('restoring brings an archived student back', (tester) async {
      setScreen(tester, const Size(412, 915));
      final s = await _pump(tester);
      await tester.tap(_showArchived);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('restore-b3')));
      await tester.pumpAndSettle();
      expect(find.text('Restore student?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm-archive')));
      await tester.pumpAndSettle();
      expect(find.text('Student restored.'), findsOneWidget);
      expect(s.classes.student('b3')!.status, StudentStatus.active);
      expect(find.text('3 students'), findsOneWidget);
      expect(find.text('No archived students.'), findsOneWidget);
    });

    testWidgets('a failed change says why', (tester) async {
      final s = await _pump(tester);
      s.admin.writeError = Exception('offline');
      await _tapAndConfirm(tester, archiveAisyah);
      expect(
        find.text('Couldn’t save. Check your connection and try again.'),
        findsOneWidget,
      );
      expect(s.classes.student('b1')!.status, StudentStatus.active);
    });
  });

  group('delete student', () {
    final deleteAisyah = find.byKey(const Key('delete-b1'));
    final confirm = find.byKey(const Key('confirm-delete'));

    testWidgets('Cancel keeps the student', (tester) async {
      final s = await _pump(tester);
      await tester.tap(deleteAisyah);
      await tester.pumpAndSettle();
      expect(find.text('Delete student?'), findsOneWidget);
      expect(
        find.textContaining('Aisyah binti Kamal will be deleted permanently.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(s.admin.changes, isEmpty);
      expect(find.text('Aisyah binti Kamal'), findsOneWidget);
    });

    testWidgets('deletes a student with no attendance', (tester) async {
      final s = await _pump(tester);
      await tester.tap(deleteAisyah);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('Student deleted.'), findsOneWidget);
      expect(s.classes.student('b1'), isNull);
      expect(find.text('Aisyah binti Kamal'), findsNothing);
      expect(find.text('1 student'), findsOneWidget);
    });

    testWidgets("says why a student marked in another class's register "
        'cannot be deleted', (tester) async {
      final s = _services();
      s.attendance.put(
        testRegister('5-mesra', entries: {'b1': AttendanceStatus.present}),
      );
      await _pump(tester, services: s);
      await tester.tap(deleteAisyah);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(
        find.text(const StudentHasAttendanceException('b1').message),
        findsOneWidget,
      );
      // Trying again would not help.
      expect(confirm, findsNothing);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Aisyah binti Kamal'), findsOneWidget);
      expect(s.classes.student('b1'), isNotNull);
    });

    testWidgets('offline, it can be tried again', (tester) async {
      final s = await _pump(tester);
      s.admin.writeError = const DeleteNeedsInternetException();
      await tester.tap(deleteAisyah);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(
        find.text('Deleting needs the internet. Connect and try again.'),
        findsOneWidget,
      );
      s.admin.writeError = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Student deleted.'), findsOneWidget);
    });

    testWidgets('cannot be closed or repeated while deleting', (tester) async {
      final s = await _pump(tester);
      final gate = s.admin.writeGate = Completer<void>();
      await tester.tap(deleteAisyah);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pump();
      expect(find.bySemanticsLabel('Deleting'), findsOneWidget);
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Delete student?'), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Delete student?'), findsNothing);
      expect(s.admin.changes, [('deleteStudent', 'b1')]);
    });
  });

  testWidgets('a class with archived students only cannot be deleted', (
    tester,
  ) async {
    final s = await _pump(
      tester,
      services: _services(
        students: [
          for (final student in _students)
            if (student.id == 'b3') student,
        ],
      ),
    );
    await tester.tap(find.byKey(const Key('delete-class')));
    await tester.pumpAndSettle();
    expect(find.text('Delete class?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();
    expect(find.text(ClassInUse.students.message), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(ClassDetailScreen), findsOneWidget);
    expect(s.classes['5-bijak']!.teacherId, 'ali');
  });

  testWidgets('a class that no longer exists has no delete button', (
    tester,
  ) async {
    await _pump(tester, classId: 'gone');
    expect(find.text('This class could not be found.'), findsOneWidget);
    expect(find.byKey(const Key('delete-class')), findsNothing);
  });

  testWidgets('the class teacher link opens Teacher assignment with this '
      'class chosen', (tester) async {
    await _pump(tester, classId: '1-amanah');
    await tester.tap(find.byKey(const Key('assign-class-teacher')));
    await tester.pumpAndSettle();
    expect(find.byType(TeacherAssignmentScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('class-field')),
        matching: find.text('1 Amanah'),
      ),
      findsOneWidget,
    );
  });

  group('states', () {
    testWidgets('loading the class', (tester) async {
      await _pump(tester, services: _services()..classes.loading = true);
      expect(find.bySemanticsLabel('Loading teachers and classes'), findsOne);
      expect(_addStudent, findsNothing);
    });

    testWidgets('loading students: Add student waits', (tester) async {
      await _pump(
        tester,
        services: _services()..classes.studentsLoading = true,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.bySemanticsLabel('Loading students'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('add-student')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('students fail to load, then Retry recovers', (tester) async {
      final s = _services();
      s.classes.studentsError = Exception('offline');
      await _pump(tester, services: s);
      expect(
        find.text('Couldn’t load the students of 5 Bijak.'),
        findsOneWidget,
      );
      // The class and its teacher still show.
      expect(find.text('Class teacher: Mr. Ali'), findsOneWidget);

      s.classes.studentsError = null;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(find.text('Aisyah binti Kamal'), findsOneWidget);
    });
  });

  group('accessibility', () {
    testWidgets('each student is a button of at least 48 dp; archive '
        'buttons are labelled', (tester) async {
      final semantics = tester.ensureSemantics();
      setScreen(tester, const Size(412, 915));
      await _pump(tester);
      final row = find.bySemanticsLabel('Aisyah binti Kamal, edit');
      expect(row, findsOneWidget);
      expect(
        tester.getSemantics(row),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
      expect(find.byTooltip('Archive Aisyah binti Kamal'), findsOneWidget);
      expect(find.byTooltip('Delete Aisyah binti Kamal'), findsOneWidget);
      expect(find.byTooltip('Delete 5 Bijak'), findsOneWidget);
      for (final heading in ['5 Bijak', 'Student list', 'A', 'C']) {
        expect(
          tester.getSemantics(find.text(heading)),
          isSemantics(label: heading, isHeader: true),
          reason: heading,
        );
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
        await tester.tap(_showArchived);
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        semantics.dispose();
      });
    }

    testWidgets('a long class fits at 360x640 with text x2', (tester) async {
      setScreen(tester, const Size(360, 640), textScale: 2);
      final students = [
        for (var i = 0; i < 24; i++)
          Student(
            id: 'x$i',
            name: 'Aishah Nur Qistina Balqis binti Wan Azlan Shah $i',
            classId: '5-bijak',
            guardianName: 'Wan Azlan Shah bin Wan Ahmad Faizal',
            guardianPhone: '+60120000${(100 + i).toString()}',
          ),
      ];
      await _pump(tester, services: _services(students: students));
      expect(tester.takeException(), isNull);
      await tester.drag(_list, const Offset(0, -20000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_addStudent.hitTestable(), findsOneWidget);
      await tester.tap(_addStudent);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
