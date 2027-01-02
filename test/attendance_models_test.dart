import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/models/day_submissions.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';

final _day = DateTime(2026, 10, 21);
final _submitted = DateTime(2026, 10, 21, 7, 28);
final _processed = DateTime(2026, 10, 21, 9, 42);

AttendanceRegister _register(
  String classId, {
  String? className,
  RegisterStatus status = RegisterStatus.submitted,
}) => AttendanceRegister(
  classId: classId,
  className: className ?? classId,
  date: _day,
  status: status,
);

void main() {
  group('AttendanceStatus', () {
    test('has readable labels', () {
      expect(AttendanceStatus.present.label, 'Present');
      expect(AttendanceStatus.absent.label, 'Absent');
      expect(AttendanceStatus.late.label, 'Late');
    });

    test('parses stored values, ignoring case and spaces', () {
      expect(AttendanceStatus.parse('present'), AttendanceStatus.present);
      expect(AttendanceStatus.parse(' Absent '), AttendanceStatus.absent);
      expect(AttendanceStatus.parse('LATE'), AttendanceStatus.late);
      expect(AttendanceStatus.parse('sick'), isNull);
      expect(AttendanceStatus.parse(1), isNull);
      expect(AttendanceStatus.parse(null), isNull);
    });
  });

  group('SchoolClass', () {
    test('round-trips through toMap and fromMap', () {
      const assigned = SchoolClass(id: 'c1', name: '5 Bijak', teacherId: 't1');
      const unassigned = SchoolClass(id: 'c2', name: '5 Mesra');
      for (final c in [assigned, unassigned]) {
        expect(SchoolClass.fromMap(c.id, c.toMap()), c);
      }
      expect(assigned.isAssigned, isTrue);
      expect(unassigned.isAssigned, isFalse);
    });

    test('tolerates a missing name and a blank teacher', () {
      final c = SchoolClass.fromMap('c9', {'name': '  ', 'teacherId': ''});
      expect(c.name, 'c9');
      expect(c.isAssigned, isFalse);
    });
  });

  group('Student', () {
    const student = Student(
      id: 's1',
      name: 'Tan Mei Ling',
      classId: 'c1',
      guardianName: 'Tan Ah Kow',
      guardianPhone: '+60123456789',
    );

    test('round-trips through toMap and fromMap', () {
      expect(Student.fromMap('s1', student.toMap()), student);
      const archived = Student(
        id: 's2',
        name: 'Ali',
        classId: 'c1',
        status: StudentStatus.archived,
      );
      expect(Student.fromMap('s2', archived.toMap()), archived);
      expect(archived.toMap()['status'], 'archived');
    });

    test('reads and writes who last changed the student', () {
      final changed = Student(
        id: 's3',
        name: 'Siti',
        classId: 'c1',
        updatedAt: DateTime(2026, 10, 21, 7, 30),
        updatedBy: 'teacher-1',
      );
      expect(Student.fromMap('s3', changed.toMap()), changed);
      expect(student.toMap()['updatedAt'], isNull);
      final read = Student.fromMap('s3', {
        ...changed.toMap(),
        'updatedAt': Timestamp.fromDate(DateTime(2026, 10, 21, 7, 30)),
      });
      expect(read.updatedAt, DateTime(2026, 10, 21, 7, 30));
      expect(read.updatedBy, 'teacher-1');
    });

    test('a past student is stored as "past_student" and never read as '
        'active', () {
      const past = Student(
        id: 's4',
        name: 'Ali',
        classId: 'c1',
        status: StudentStatus.pastStudent,
      );
      expect(past.toMap()['status'], 'past_student');
      expect(Student.fromMap('s4', past.toMap()), past);
      expect(StudentStatus.parse(' Past_Student '), StudentStatus.pastStudent);
    });

    test('an unknown status counts as active', () {
      final read = Student.fromMap('s1', {
        ...student.toMap(),
        'status': 'graduated',
      });
      expect(read.status, StudentStatus.active);
    });

    test('rejects a student with no name or class', () {
      expect(
        () => Student.fromMap('s1', {'classId': 'c1'}),
        throwsFormatException,
      );
      expect(
        () => Student.fromMap('s1', {'name': 'Ali'}),
        throwsFormatException,
      );
    });
  });

  group('AttendanceRegister', () {
    final register = AttendanceRegister(
      classId: '5-bijak',
      className: '5 Bijak',
      date: DateTime(2026, 10, 21, 15, 30),
      teacherId: 't1',
      entries: const {
        's1': AttendanceStatus.present,
        's2': AttendanceStatus.absent,
        's3': AttendanceStatus.late,
        's4': AttendanceStatus.present,
      },
      submittedAt: _submitted,
    );

    test('the ID is the class and the date, one register per day', () {
      expect(register.id, '5-bijak_2026-10-21');
      expect(
        AttendanceRegister.idFor('c1', DateTime(2026, 1, 5)),
        'c1_2026-01-05',
      );
      // The time of day does not matter.
      expect(register.date, DateTime(2026, 10, 21));
      expect(
        AttendanceRegister.idFor('c1', DateTime(2026, 1, 5, 23, 59)),
        AttendanceRegister.idFor('c1', DateTime(2026, 1, 5)),
      );
    });

    test('parses only real yyyy-MM-dd dates', () {
      expect(
        AttendanceRegister.parseDateKey('2026-10-21'),
        DateTime(2026, 10, 21),
      );
      expect(AttendanceRegister.parseDateKey('2026-02-30'), isNull);
      expect(AttendanceRegister.parseDateKey('21/10/2026'), isNull);
      expect(AttendanceRegister.parseDateKey('2026-1-5'), isNull);
      expect(AttendanceRegister.parseDateKey(null), isNull);
    });

    test('counts each mark', () {
      expect(register.count(AttendanceStatus.present), 2);
      expect(register.count(AttendanceStatus.absent), 1);
      expect(register.count(AttendanceStatus.late), 1);
    });

    test('writes the fields in docs/data-model.md', () {
      expect(register.toMap(), {
        'classId': '5-bijak',
        'className': '5 Bijak',
        'date': '2026-10-21',
        'teacherId': 't1',
        'entries': {
          's1': 'present',
          's2': 'absent',
          's3': 'late',
          's4': 'present',
        },
        'status': 'submitted',
        'submittedAt': _submitted,
        'processedAt': null,
        'processedBy': null,
        'editedAt': null,
      });
    });

    test('round-trips through toMap and fromMap', () {
      final processed = register.markedProcessed(by: 'admin-1', at: _processed);
      final edited = register.resubmitted(entries: const {}, at: _processed);
      for (final r in [register, processed, edited]) {
        expect(AttendanceRegister.fromMap(r.id, r.toMap()), r);
      }
    });

    test('reads Firestore timestamps', () {
      final read = AttendanceRegister.fromMap(register.id, {
        ...register.toMap(),
        'submittedAt': Timestamp.fromDate(_submitted),
        'processedAt': Timestamp.fromDate(_processed),
        'editedAt': Timestamp.fromDate(_processed),
      });
      expect(read.submittedAt, _submitted);
      expect(read.processedAt, _processed);
      expect(read.editedAt, _processed);
      expect(read.isEdited, isTrue);
    });

    test('skips unknown marks and recovers the class and date from the ID', () {
      final read = AttendanceRegister.fromMap('5-bijak_2026-10-21', {
        'entries': {'s1': 'present', 's2': 'sick', 's3': 7},
        'status': 'weird',
      });
      expect(read.classId, '5-bijak');
      expect(read.className, '5-bijak');
      expect(read.date, DateTime(2026, 10, 21));
      expect(read.entries, {'s1': AttendanceStatus.present});
      expect(read.status, RegisterStatus.submitted);
      expect(read.submittedAt, isNull);
    });

    test('class IDs may contain underscores', () {
      final read = AttendanceRegister.fromMap('form_5_bijak_2026-10-21', {});
      expect(read.classId, 'form_5_bijak');
      expect(read.id, 'form_5_bijak_2026-10-21');
    });

    test('rejects a register with no class or date anywhere', () {
      expect(
        () => AttendanceRegister.fromMap('nonsense', {}),
        throwsFormatException,
      );
    });

    group('status changes', () {
      test('Done records who and when', () {
        final done = register.markedProcessed(by: 'admin-1', at: _processed);
        expect(done.status, RegisterStatus.processed);
        expect(done.isProcessed, isTrue);
        expect(done.processedBy, 'admin-1');
        expect(done.processedAt, _processed);
        // The teacher's part is untouched.
        expect(done.entries, register.entries);
        expect(done.submittedAt, register.submittedAt);
        expect(done.id, register.id);
      });

      test('Undo clears who and when', () {
        final undone = register
            .markedProcessed(by: 'admin-1', at: _processed)
            .markedUnprocessed();
        expect(undone, register);
        expect(undone.processedAt, isNull);
        expect(undone.processedBy, isNull);
      });

      test('a resubmission changes only the marks and the two times', () {
        final edited = register.resubmitted(
          entries: const {'s1': AttendanceStatus.absent},
          at: _processed,
        );
        expect(edited.entries, {'s1': AttendanceStatus.absent});
        expect(edited.submittedAt, _processed);
        expect(edited.editedAt, _processed);
        expect(edited.isEdited, isTrue);
        expect(register.isEdited, isFalse);
        expect(edited.teacherId, register.teacherId);
        expect(edited.className, register.className);
        expect(edited.status, RegisterStatus.submitted);
      });

      test('Done and Undo keep editedAt', () {
        final edited = register.resubmitted(
          entries: register.entries,
          at: _processed,
        );
        final done = edited.markedProcessed(by: 'admin-1', at: _processed);
        expect(done.editedAt, _processed);
        expect(done.markedUnprocessed().editedAt, _processed);
      });
    });
  });

  group('DaySubmissions', () {
    test('lists unprocessed registers first, each group by class name', () {
      final day = DaySubmissions.from([
        _register('a', className: '5 Jujur', status: RegisterStatus.processed),
        _register('b', className: '5 Mesra'),
        _register('c', className: '4 Mesra', status: RegisterStatus.processed),
        _register('d', className: '4 Cerdik'),
      ], const []);
      expect(day.registers.map((r) => r.className), [
        '4 Cerdik',
        '5 Mesra',
        '4 Mesra',
        '5 Jujur',
      ]);
      expect(day.awaitingProcessing, 2);
    });

    test('lists assigned classes with no register as not submitted', () {
      final day = DaySubmissions.from(
        [_register('c1')],
        const [
          SchoolClass(id: 'c1', name: '5 Bijak', teacherId: 't1'),
          SchoolClass(id: 'c3', name: '5 Setia', teacherId: 't3'),
          SchoolClass(id: 'c2', name: '4 Setia', teacherId: 't2'),
          // No teacher, so no register is expected.
          SchoolClass(id: 'c4', name: '1 Amanah'),
        ],
      );
      expect(day.notSubmitted.map((c) => c.name), ['4 Setia', '5 Setia']);
    });

    test('counts how many of the assigned classes have submitted', () {
      final day = DaySubmissions.from(
        [
          _register('c1'),
          // A class with no teacher is listed but not counted.
          _register('c4'),
        ],
        const [
          SchoolClass(id: 'c1', name: '5 Bijak', teacherId: 't1'),
          SchoolClass(id: 'c2', name: '4 Setia', teacherId: 't2'),
          SchoolClass(id: 'c3', name: '5 Setia', teacherId: 't3'),
          SchoolClass(id: 'c4', name: '1 Amanah'),
        ],
      );
      expect(day.registers, hasLength(2));
      expect(day.expectedCount, 3);
      expect(day.submittedCount, 1);
    });

    test('keeps a register whose class has since been removed', () {
      final day = DaySubmissions.from([_register('gone')], const []);
      expect(day.registers.single.classId, 'gone');
      expect(day.notSubmitted, isEmpty);
    });
  });
}
