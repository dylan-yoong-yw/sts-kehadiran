import 'dart:typed_data';

import '../core/date_format.dart';
import '../models/attendance_register.dart';
import '../models/attendance_status.dart';
import '../models/school_class.dart';
import '../models/student.dart';
import 'class_service.dart';
import 'register_service.dart';
import 'xlsx_writer.dart';

/// One student's line in a class's monthly report.
class ReportRow {
  ReportRow({required this.name, this.note, required this.marks});

  final String name;

  /// Why the student is listed although not active in the class, e.g.
  /// "archived", "past student" or "transferred"; null for an active
  /// student.
  final String? note;

  /// The student's mark on each of the report's dates, in order; null when
  /// not marked that day.
  final List<AttendanceStatus?> marks;

  int get present => _count(AttendanceStatus.present);
  int get late => _count(AttendanceStatus.late);
  int get absent => _count(AttendanceStatus.absent);

  /// Days marked at all.
  int get marked => marks.where((m) => m != null).length;

  /// Share of marked days present or late (0 to 1), as in the AI summary's
  /// statistics; null when never marked.
  double? get rate => marked == 0 ? null : (present + late) / marked;

  /// Below the 80% mark the school follows up on (FR-05).
  bool get belowThreshold => (rate ?? 1) < ClassReport.threshold;

  int _count(AttendanceStatus status) => marks.where((m) => m == status).length;
}

/// A class's attendance for one month: a column per school day with a
/// submitted register, and a row per student.
class ClassReport {
  ClassReport({
    required this.schoolClass,
    required this.dates,
    required this.rows,
  });

  /// Attendance below this share is flagged (FR-05: 80%).
  static const threshold = 0.8;

  final SchoolClass schoolClass;

  /// The school days with a register, oldest first.
  final List<DateTime> dates;

  /// The students, by name.
  final List<ReportRow> rows;

  /// Share of all marks present or late (0 to 1); null with no marks.
  double? get classRate {
    var attended = 0;
    var marked = 0;
    for (final row in rows) {
      attended += row.present + row.late;
      marked += row.marked;
    }
    return marked == 0 ? null : attended / marked;
  }

  /// [schoolClass]'s report from its [registers] for the month.
  ///
  /// Lists the class's active students, and also anyone marked in one of
  /// the registers who is no longer active in the class: archived students
  /// ("archived"), graduates ("past student"), students since moved to another class ("transferred",
  /// found in [allStudents]), and unknown IDs ("no longer on record").
  factory ClassReport.build({
    required SchoolClass schoolClass,
    required List<AttendanceRegister> registers,
    required List<Student> classStudents,
    Map<String, Student> allStudents = const {},
  }) {
    // One register per day; if a day comes twice, the later one wins.
    final byDay = <DateTime, AttendanceRegister>{
      for (final r in registers)
        if (r.classId == schoolClass.id) r.date: r,
    };
    final dates = byDay.keys.toList()..sort();
    final ordered = [for (final d in dates) byDay[d]!];

    final marked = {for (final r in ordered) ...r.entries.keys};
    final inClass = {for (final s in classStudents) s.id: s};
    final ids = <String>{
      for (final s in classStudents)
        if (s.status == StudentStatus.active || marked.contains(s.id)) s.id,
      ...marked,
    };

    final rows = [
      for (final id in ids)
        ReportRow(
          name: inClass[id]?.name ?? allStudents[id]?.name ?? 'Student $id',
          note: switch ((inClass[id], allStudents[id])) {
            (final s?, _) when s.status == StudentStatus.active => null,
            (final s?, _) when s.status == StudentStatus.pastStudent =>
              'past student',
            (_?, _) => 'archived',
            (null, _?) => 'transferred',
            (null, null) => 'no longer on record',
          },
          marks: [for (final r in ordered) r.entries[id]],
        ),
    ]..sort((a, b) => compareNames(a.name, b.name));

    return ClassReport(schoolClass: schoolClass, dates: dates, rows: rows);
  }
}

/// Loads every class's month for the admin's monthly report (FR-05).
class MonthlyReportService {
  MonthlyReportService({required this.classes, required this.registers});

  final ClassService classes;
  final RegisterService registers;

  /// Each class's report for the month of [month], classes by name.
  Future<List<ClassReport>> load(DateTime month) async {
    final schoolClasses = sortClasses(await classes.watchClasses().first);
    final students = await Future.wait([
      for (final c in schoolClasses) classes.watchStudents(c.id).first,
    ]);
    final monthRegisters = await Future.wait([
      for (final c in schoolClasses)
        registers.watchRegisters(c.id, month).first,
    ]);
    final allStudents = {
      for (final list in students)
        for (final s in list) s.id: s,
    };
    return [
      for (final (i, c) in schoolClasses.indexed)
        ClassReport.build(
          schoolClass: c,
          registers: monthRegisters[i],
          classStudents: students[i],
          allStudents: allStudents,
        ),
    ];
  }
}

/// The monthly report as an Excel workbook: one sheet (tab) per class,
/// named after the class, listing each student's mark on each school day
/// of the month and their attendance %.
abstract final class MonthlyReportWorkbook {
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// e.g. "December 2026".
  static String monthLabel(DateTime month) =>
      '${_months[month.month - 1]} ${month.year}';

  /// e.g. "STS_Kehadiran_Attendance_2026-12.xlsx".
  static String fileName(DateTime month) =>
      'STS_Kehadiran_Attendance_${month.year}-'
      '${month.month.toString().padLeft(2, '0')}.xlsx';

  /// The .xlsx file's bytes.
  static Uint8List build(
    List<ClassReport> reports, {
    required DateTime month,
    required DateTime generatedAt,
  }) => XlsxWriter.build(
    sheets(reports, month: month, generatedAt: generatedAt),
    modified: generatedAt,
  );

  /// One sheet per class, in the order given; a single note sheet when
  /// there are no classes.
  static List<XlsxSheet> sheets(
    List<ClassReport> reports, {
    required DateTime month,
    required DateTime generatedAt,
  }) {
    if (reports.isEmpty) {
      return [
        XlsxSheet(
          name: 'No classes',
          rows: [
            ..._heading(month, generatedAt),
            [const XlsxCell.text('There are no classes yet.', XlsxStyle.note)],
          ],
        ),
      ];
    }
    final used = <String>{};
    return [
      for (final report in reports)
        sheet(
          report,
          month: month,
          generatedAt: generatedAt,
          name: _uniqueName(report.schoolClass.name, used),
        ),
    ];
  }

  /// [report]'s sheet, named [name] (the class's name by default).
  static XlsxSheet sheet(
    ClassReport report, {
    required DateTime month,
    required DateTime generatedAt,
    String? name,
  }) {
    const t = XlsxCell.text;
    final dates = report.dates;
    final low = report.rows.where((r) => r.belowThreshold).length;
    final rows = <List<XlsxCell>>[
      ..._heading(month, generatedAt),
      [
        t('Class: ${report.schoolClass.name}', XlsxStyle.section),
        for (var i = 0; i < dates.length + 5; i++)
          const XlsxCell.empty(XlsxStyle.section),
      ],
      [
        t('School days recorded: ${dates.length}'),
        const XlsxCell.empty(),
        t('Class attendance: ${_percent(report.classRate)}', XlsxStyle.bold),
        const XlsxCell.empty(),
        const XlsxCell.empty(),
        const XlsxCell.empty(),
        t(
          'Below 80%: $low ${low == 1 ? 'student' : 'students'}',
          low == 0 ? XlsxStyle.bold : XlsxStyle.warning,
        ),
      ],
    ];

    if (dates.isEmpty) {
      rows.add([
        t(
          'No attendance was submitted for this class in '
          '${monthLabel(month)}.',
          XlsxStyle.note,
        ),
      ]);
    } else {
      // Totals before the days, next to each name.
      rows.add([
        t('No.', XlsxStyle.header),
        t('Student', XlsxStyle.header),
        t('Present', XlsxStyle.header),
        t('Late', XlsxStyle.header),
        t('Absent', XlsxStyle.header),
        t('Attendance %', XlsxStyle.header),
        for (final d in dates) t(_dayHeader(d), XlsxStyle.header),
      ]);
      if (report.rows.isEmpty) {
        rows.add([t('No students in this class.', XlsxStyle.note)]);
      }
      for (final (i, row) in report.rows.indexed) {
        final rowRate = row.rate;
        rows.add([
          XlsxCell.number(i + 1, XlsxStyle.cellCentred),
          t(
            row.note == null ? row.name : '${row.name} (${row.note})',
            XlsxStyle.cell,
          ),
          XlsxCell.number(row.present, XlsxStyle.cellCentred),
          XlsxCell.number(row.late, XlsxStyle.cellCentred),
          XlsxCell.number(row.absent, XlsxStyle.cellCentred),
          if (rowRate == null)
            t('–', XlsxStyle.cellCentred)
          else
            XlsxCell.number(
              _round(rowRate),
              row.belowThreshold ? XlsxStyle.percentLow : XlsxStyle.percent,
            ),
          for (final mark in row.marks)
            switch (mark) {
              null => t('–', XlsxStyle.cellCentred),
              AttendanceStatus.absent => t('A', XlsxStyle.absent),
              AttendanceStatus.late => t('L', XlsxStyle.late),
              AttendanceStatus.present => t('P', XlsxStyle.cellCentred),
            },
        ]);
      }
    }

    return XlsxSheet(
      name: name ?? report.schoolClass.name,
      rows: rows,
      columnWidths: [
        6, // No.
        34, // Student
        9, // Present
        9, // Late
        9, // Absent
        13, // Attendance %
        for (var i = 0; i < dates.length; i++) 10, // days
      ],
    );
  }

  /// The title lines at the top of every sheet, then a blank line.
  static List<List<XlsxCell>> _heading(DateTime month, DateTime generatedAt) {
    const t = XlsxCell.text;
    return [
      [t('STS Kehadiran – Monthly Attendance Report', XlsxStyle.title)],
      [t('Month: ${monthLabel(month)}', XlsxStyle.bold)],
      [
        t(
          'Generated: ${DateFormats.dayMonthYear(generatedAt)}, '
          '${DateFormats.time(generatedAt)}',
          XlsxStyle.note,
        ),
      ],
      [
        t(
          'Key: P = Present, L = Late, A = Absent, – = not marked. '
          'Attendance % counts present and late days out of days marked; '
          'below 80% is shown in red.',
          XlsxStyle.note,
        ),
      ],
      [],
    ];
  }

  /// A tab name for [className] not yet in [used] (Excel needs them
  /// different, ignoring case), added to [used].
  static String _uniqueName(String className, Set<String> used) {
    final base = XlsxSheet(name: className, rows: const []).name;
    var name = base;
    for (var n = 2; used.contains(name.toLowerCase()); n++) {
      final suffix = ' ($n)';
      final room = 31 - suffix.length;
      name = '${base.length > room ? base.substring(0, room) : base}$suffix';
    }
    used.add(name.toLowerCase());
    return name;
  }

  /// e.g. "Mon 1/12": short enough for a narrow column, with the weekday.
  static String _dayHeader(DateTime date) =>
      '${const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][date.weekday - 1]}'
      ' ${date.day}/${date.month}';

  /// e.g. "92.6%"; "–" for no rate.
  static String _percent(double? rate) =>
      rate == null ? '–' : '${(rate * 100).toStringAsFixed(1)}%';

  /// [rate] to 4 decimals (0.1% steps when shown), so the file holds no
  /// long fractions.
  static double _round(double rate) => (rate * 10000).round() / 10000;
}
