import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/screens/admin/monthly_report_screen.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/monthly_report.dart';
import 'package:sts_kehadiran/services/register_service.dart';
import 'package:sts_kehadiran/services/xlsx_writer.dart';

const _p = AttendanceStatus.present;
const _a = AttendanceStatus.absent;
const _l = AttendanceStatus.late;

const _bijak = SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 't1');
const _mesra = SchoolClass(id: '5-mesra', name: '5 Mesra', teacherId: 't2');

const _students = [
  Student(id: 's1', name: 'Tan Mei Ling', classId: '5-bijak'),
  Student(id: 's2', name: 'Alvin Jong', classId: '5-bijak'),
  Student(
    id: 's3',
    name: 'Ivy Tiong',
    classId: '5-bijak',
    status: StudentStatus.archived,
  ),
  // Moved to 5 Mesra after 1 December.
  Student(id: 's4', name: 'Rachel Chai', classId: '5-mesra'),
];

AttendanceRegister _register(
  String classId,
  int day,
  Map<String, AttendanceStatus> entries,
) => AttendanceRegister(
  classId: classId,
  className: classId,
  date: DateTime(2026, 12, day),
  entries: entries,
);

final _bijakRegisters = [
  _register('5-bijak', 2, {'s1': _p, 's2': _a}),
  _register('5-bijak', 1, {'s1': _p, 's2': _l, 's3': _a, 's4': _p}),
];

/// Registers by class, for the month of December 2026 only.
class _FakeRegisters extends Fake implements RegisterService {
  _FakeRegisters(this.registers);

  final List<AttendanceRegister> registers;

  @override
  Stream<List<AttendanceRegister>> watchRegisters(
    String classId,
    DateTime month,
  ) => Stream.value([
    for (final r in registers)
      if (r.classId == classId &&
          r.date.year == month.year &&
          r.date.month == month.month)
        r,
  ]);
}

/// Classes and students that answer at once. (The in-memory sample
/// service finishes its streams on the real event loop, which widget tests'
/// fake clock never runs, so a report would never finish loading.)
class _FakeClasses extends Fake implements ClassService {
  _FakeClasses(this.classes, [this.students = const []]);

  final List<SchoolClass> classes;
  final List<Student> students;

  @override
  Stream<List<SchoolClass>> watchClasses() => Stream.value(classes);

  @override
  Stream<List<Student>> watchStudents(String classId) => Stream.value([
    for (final s in students)
      if (s.classId == classId) s,
  ]);
}

void main() {
  group('ClassReport.build', () {
    final report = ClassReport.build(
      schoolClass: _bijak,
      registers: _bijakRegisters,
      classStudents: _students.where((s) => s.classId == '5-bijak').toList(),
      allStudents: {for (final s in _students) s.id: s},
    );

    test('one column per school day, oldest first', () {
      expect(report.dates, [DateTime(2026, 12, 1), DateTime(2026, 12, 2)]);
    });

    test('lists active students, and archived or transferred ones only '
        'when marked, by name', () {
      expect(
        [for (final r in report.rows) (r.name, r.note)],
        [
          ('Alvin Jong', null),
          ('Ivy Tiong', 'archived'),
          ('Rachel Chai', 'transferred'),
          ('Tan Mei Ling', null),
        ],
      );
    });

    test('lists past students only when marked, and says so', () {
      Student past(String id, String name) => Student(
        id: id,
        name: name,
        classId: '5-bijak',
        status: StudentStatus.pastStudent,
      );
      final report = ClassReport.build(
        schoolClass: _bijak,
        registers: _bijakRegisters,
        classStudents: [past('s1', 'Tan Mei Ling'), past('s9', 'Gopal Raj')],
      );
      expect([
        for (final r in report.rows) (r.name, r.note),
      ], contains(('Tan Mei Ling', 'past student')));
      expect(report.rows.map((r) => r.name), isNot(contains('Gopal Raj')));
    });

    test('marks per day, counts and attendance % (late counts as '
        'attending)', () {
      final alvin = report.rows.first;
      expect(alvin.marks, [_l, _a]);
      expect((alvin.present, alvin.late, alvin.absent), (0, 1, 1));
      expect(alvin.rate, 0.5);

      final rachel = report.rows[2];
      expect(rachel.marks, [_p, null]);
      expect(rachel.rate, 1.0);
      expect(
        [for (final r in report.rows) r.belowThreshold],
        [true, true, false, false],
      );

      // 4 present or late out of 6 marks.
      expect(report.classRate, closeTo(4 / 6, 1e-9));
    });

    test('a class with no registers has no dates and no rate', () {
      final empty = ClassReport.build(
        schoolClass: _mesra,
        registers: const [],
        classStudents: [_students.last],
      );
      expect(empty.dates, isEmpty);
      expect(empty.rows.single.marks, isEmpty);
      expect(empty.rows.single.rate, isNull);
      expect(empty.classRate, isNull);
    });
  });

  group('MonthlyReportWorkbook', () {
    final reports = [
      ClassReport.build(
        schoolClass: _bijak,
        registers: _bijakRegisters,
        classStudents: _students.where((s) => s.classId == '5-bijak').toList(),
      ),
      ClassReport.build(
        schoolClass: _mesra,
        registers: const [],
        classStudents: [_students.last],
      ),
    ];
    final sheets = MonthlyReportWorkbook.sheets(
      reports,
      month: DateTime(2026, 12),
      generatedAt: DateTime(2026, 12, 21, 9, 5),
    );
    List<String?> texts(List<XlsxCell> row) => [for (final c in row) c.text];
    List<List<String?>> rowsOf(XlsxSheet sheet) =>
        sheet.rows.map(texts).toList();

    test('the file name shows the month', () {
      expect(
        MonthlyReportWorkbook.fileName(DateTime(2026, 12)),
        'STS_Kehadiran_Attendance_2026-12.xlsx',
      );
    });

    test('one tab per class, named after the class, with the month at the '
        'top', () {
      expect([for (final s in sheets) s.name], ['5 Bijak', '5 Mesra']);
      for (final sheet in sheets) {
        expect(rowsOf(sheet)[1], ['Month: December 2026']);
      }
    });

    test('a class tab has its header and a row per student', () {
      final rows = rowsOf(sheets.first);
      final top = rows.indexWhere((r) => r.firstOrNull == 'Class: 5 Bijak');
      expect(top, greaterThan(0));
      expect(rows[top + 1][2], 'Class attendance: 66.7%');
      // Alvin (50%) and Ivy (0%) are below 80%.
      expect(rows[top + 1].last, 'Below 80%: 2 students');
      expect(rows[top + 2], [
        'No.',
        'Student',
        'Present',
        'Late',
        'Absent',
        'Attendance %',
        'Tue 1/12',
        'Wed 2/12',
      ]);
      final alvin = sheets.first.rows[top + 3];
      expect(texts(alvin).sublist(1, 2), ['Alvin Jong']);
      expect([for (final c in alvin.sublist(2, 6)) c.number], [0, 1, 1, 0.5]);
      expect(texts(alvin).sublist(6), ['L', 'A']);
      expect(alvin[5].style, XlsxStyle.percentLow);
    });

    test('a class with no registers says so', () {
      final rows = rowsOf(sheets.last);
      final top = rows.indexWhere((r) => r.firstOrNull == 'Class: 5 Mesra');
      expect(
        rows[top + 2].single,
        'No attendance was submitted for this class in December 2026.',
      );
    });

    test('tab names stay different, ignoring case', () {
      ClassReport named(String id, String name) => ClassReport.build(
        schoolClass: SchoolClass(id: id, name: name),
        registers: const [],
        classStudents: const [],
      );
      final names = [
        for (final s in MonthlyReportWorkbook.sheets(
          [named('a', '5 Bijak'), named('b', '5 bijak'), named('c', '5/Bijak')],
          month: DateTime(2026, 12),
          generatedAt: DateTime(2026, 12, 21),
        ))
          s.name,
      ];
      expect(names, ['5 Bijak', '5 bijak (2)', '5 Bijak (3)']);
    });

    test('no classes gives one note tab', () {
      final only = MonthlyReportWorkbook.sheets(
        const [],
        month: DateTime(2026, 12),
        generatedAt: DateTime(2026, 12, 21),
      ).single;
      expect(only.name, 'No classes');
    });

    test('builds a ZIP file (.xlsx) with the workbook parts', () {
      final bytes = MonthlyReportWorkbook.build(
        reports,
        month: DateTime(2026, 12),
        generatedAt: DateTime(2026, 12, 21),
      );
      // "PK\x03\x04": a ZIP file's first entry.
      expect(bytes.sublist(0, 4), [0x50, 0x4B, 0x03, 0x04]);
      final text = latin1.decode(bytes, allowInvalid: true);
      for (final part in [
        '[Content_Types].xml',
        'xl/workbook.xml',
        'xl/styles.xml',
        'xl/worksheets/sheet1.xml',
        'xl/worksheets/sheet2.xml',
      ]) {
        expect(text, contains(part));
      }
      expect(text, contains('Alvin Jong'));
    });
  });

  group('XlsxWriter', () {
    test('column names', () {
      expect([0, 1, 25, 26, 27, 51, 52, 701, 702].map(XlsxWriter.columnName), [
        'A',
        'B',
        'Z',
        'AA',
        'AB',
        'AZ',
        'BA',
        'ZZ',
        'AAA',
      ]);
    });

    test('escapes markup and drops characters XML does not allow', () {
      expect(
        XlsxWriter.escape('A & B <C> "D"\u0001'),
        'A &amp; B &lt;C&gt; '
        '&quot;D&quot;',
      );
    });

    test('CRC-32 matches the standard check value', () {
      expect(ZipWriter.crc32(ascii.encode('123456789')), 0xCBF43926);
    });

    test('sheet names are cut to 31 characters without [ ] : * ? / \\', () {
      expect(
        XlsxSheet(
          name: 'Class 5/6: report [December] 2026 extra',
          rows: [],
        ).name,
        'Class 5 6  report  December  20',
      );
    });
  });

  group('MonthlyReportScreen', () {
    Future<List<(Uint8List, String, String)>> pump(
      WidgetTester tester, {
      List<AttendanceRegister>? registers,
      AppThemeMode mode = AppThemeMode.light,
    }) async {
      addTearDown(() => AppTheme.forMode(AppThemeMode.light));
      final saved = <(Uint8List, String, String)>[];
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ClassService>.value(
              value: _FakeClasses(const [_bijak, _mesra], _students),
            ),
            Provider<RegisterService>.value(
              value: _FakeRegisters(registers ?? _bijakRegisters),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.forMode(mode),
            home: MonthlyReportScreen(
              now: () => DateTime(2026, 12, 21, 10),
              save: (bytes, name, type) async => saved.add((bytes, name, type)),
            ),
          ),
        ),
      );
      await tester.pump();
      return saved;
    }

    testWidgets('opens on this month; next month is off', (tester) async {
      await pump(tester);
      expect(find.text('Monthly Report'), findsOneWidget);
      expect(find.text('December 2026'), findsOneWidget);
      final next = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.chevron_right_rounded),
      );
      expect(next.onPressed, isNull);

      await tester.tap(find.byTooltip('Previous month'));
      await tester.pump();
      expect(find.text('November 2026'), findsOneWidget);
    });

    testWidgets('the month arrows stand out in the dark', (tester) async {
      await pump(tester, mode: AppThemeMode.dark);
      for (final month in ['Previous month', 'Next month']) {
        final button = tester.widget<IconButton>(
          find.ancestor(
            of: find.byTooltip(month),
            matching: find.byType(IconButton),
          ),
        );
        expect(button.color, AppPalette.dark.navy, reason: month);
      }
    });

    testWidgets('Generate Excel Report saves the month as an .xlsx', (
      tester,
    ) async {
      final saved = await pump(tester);
      await tester.tap(find.byKey(const Key('generate-report')));
      await tester.pumpAndSettle();

      expect(saved, hasLength(1));
      final (bytes, name, type) = saved.single;
      expect(name, 'STS_Kehadiran_Attendance_2026-12.xlsx');
      expect(type, xlsxMimeType);
      expect(bytes.sublist(0, 2), [0x50, 0x4B]);
      expect(find.byKey(const Key('report-done')), findsOneWidget);
    });

    testWidgets('shows an error when the report cannot be made', (
      tester,
    ) async {
      final saved = <String>[];
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ClassService>.value(value: _FakeClasses(const [_bijak])),
            Provider<RegisterService>.value(value: _FakeRegisters(const [])),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: MonthlyReportScreen(
              now: () => DateTime(2026, 12, 21),
              save: (_, name, _) async {
                saved.add(name);
                throw StateError('no space');
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('generate-report')));
      await tester.pumpAndSettle();
      expect(saved, hasLength(1));
      expect(find.textContaining('Couldn’t create the report'), findsOneWidget);
    });
  });
}
