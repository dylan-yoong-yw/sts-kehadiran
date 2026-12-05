import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/services/attendance_stats_calculator.dart';
import 'package:sts_kehadiran/services/pii_guard.dart';
import 'package:sts_kehadiran/services/student_code_mapper.dart';

/// A class of [count] students with names, guardians and phone numbers.
List<Student> _students(int count) => [
  for (var i = 1; i <= count; i++)
    Student(
      id: 'student-${i.toString().padLeft(2, '0')}',
      name: 'Pelajar Nombor $i',
      classId: '5-bijak',
      guardianName: 'Penjaga Nombor $i',
      guardianPhone: '+60 12-345 ${(6000 + i).toString()}',
    ),
];

/// A month in which student i is absent on day i % 5, and present
/// otherwise.
List<AttendanceRegister> _month(List<Student> students) => [
  for (var day = 1; day <= 5; day++)
    AttendanceRegister(
      classId: '5-bijak',
      className: '5 Bijak',
      date: DateTime(2026, 10, day),
      entries: {
        for (final (i, student) in students.indexed)
          student.id: i % 5 == day - 1
              ? AttendanceStatus.absent
              : AttendanceStatus.present,
      },
    ),
];

void main() {
  group('StudentCodeMapper (FR-AI-02)', () {
    test('AC1: a 35-student class is sent with no names or phones', () {
      final students = _students(35);
      final stats = AttendanceStatsCalculator.compute(
        classId: '5-bijak',
        className: '5 Bijak',
        month: DateTime(2026, 10),
        registers: _month(students),
      );

      final anonymised = StudentCodeMapper.anonymise(stats, language: 'en');
      final sent = jsonEncode(anonymised.payload);

      for (final student in students) {
        expect(sent, isNot(contains(student.name)));
        expect(sent, isNot(contains(student.guardianName)));
        expect(sent, isNot(contains(student.id)));
        expect(sent, isNot(contains('345 ')));
      }
      expect(
        () => PiiGuard.check(anonymised.payload, students),
        returnsNormally,
      );
      final codes = [
        for (final row in anonymised.payload['students']! as List)
          (row as Map)['code'],
      ];
      expect(codes, [
        for (var i = 1; i <= 35; i++) 'S${i.toString().padLeft(2, '0')}',
      ]);
      expect(anonymised.codeToStudentId, hasLength(35));
    });

    test('codes follow student ID order and keep the counts', () {
      final stats = AttendanceStatsCalculator.compute(
        classId: '5-bijak',
        className: '5 Bijak',
        month: DateTime(2026, 10),
        registers: [
          AttendanceRegister(
            classId: '5-bijak',
            className: '5 Bijak',
            date: DateTime(2026, 10, 1),
            entries: const {
              'b-student': AttendanceStatus.absent,
              'a-student': AttendanceStatus.present,
            },
          ),
        ],
      );

      final anonymised = StudentCodeMapper.anonymise(stats, language: 'ms');

      expect(anonymised.codeToStudentId, {
        'S01': 'a-student',
        'S02': 'b-student',
      });
      expect(anonymised.payload, {
        'class': '5 Bijak',
        'month': '2026-10',
        'schoolDays': 1,
        'classRate': 50.0,
        'previousClassRate': null,
        'students': [
          {'code': 'S01', 'present': 1, 'absent': 0, 'late': 0, 'rate': 100.0},
          {'code': 'S02', 'present': 0, 'absent': 1, 'late': 0, 'rate': 0.0},
        ],
        'lowAttendance': ['S02'],
        'absencesByDate': {'2026-10-01': 1},
        'topAbsenceDates': ['2026-10-01'],
        'language': 'ms',
      });
    });

    test('rounds rates to one decimal place', () {
      final stats = AttendanceStatsCalculator.compute(
        classId: '5-bijak',
        className: '5 Bijak',
        month: DateTime(2026, 10),
        registers: [
          for (final (day, mark) in [
            (1, AttendanceStatus.present),
            (2, AttendanceStatus.present),
            (5, AttendanceStatus.absent),
          ])
            AttendanceRegister(
              classId: '5-bijak',
              className: '5 Bijak',
              date: DateTime(2026, 10, day),
              entries: {'s1': mark},
            ),
        ],
      );

      final payload = StudentCodeMapper.anonymise(
        stats,
        language: 'en',
      ).payload;

      expect(payload['classRate'], 66.7);
    });

    test('rejects languages other than en and ms', () {
      final stats = AttendanceStatsCalculator.compute(
        classId: '5-bijak',
        className: '5 Bijak',
        month: DateTime(2026, 10),
        registers: const [],
      );

      expect(
        () => StudentCodeMapper.anonymise(stats, language: 'zh'),
        throwsArgumentError,
      );
    });

    test('puts names back into the reply and leaves unknown codes', () {
      final students = _students(2);
      final stats = AttendanceStatsCalculator.compute(
        classId: '5-bijak',
        className: '5 Bijak',
        month: DateTime(2026, 10),
        registers: _month(students),
      );
      final anonymised = StudentCodeMapper.anonymise(stats, language: 'en');

      final text = StudentCodeMapper.restoreNames(
        'S01 and S02 need follow-up. S99 is not in this class.',
        anonymised,
        {for (final student in students) student.id: student},
      );

      expect(
        text,
        'Pelajar Nombor 1 and Pelajar Nombor 2 need follow-up. '
        'S99 is not in this class.',
      );
    });
  });
}
