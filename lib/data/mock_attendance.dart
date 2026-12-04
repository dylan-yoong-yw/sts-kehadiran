import '../models/attendance_register.dart';
import '../models/attendance_status.dart';
import '../models/school_class.dart';
import '../models/student.dart';
import '../models/teacher.dart';
import '../services/attendance_service.dart';
import '../services/class_service.dart';
import '../services/teacher_service.dart';

/// Sample teachers, classes, students and registers, so the admin screens
/// can be
/// used before teachers submit real registers (run without
/// `--dart-define=USE_FIRESTORE=true`).
///
/// Today matches the home screen's sample agenda: 3 registers awaiting
/// processing and 2 classes not yet submitted. Yesterday's registers are
/// all processed.
abstract final class MockAttendance {
  static const _admin = 'sample-admin';

  /// Invented sample teachers ("Contoh" is Malay for "example"), with the
  /// classes each is class teacher of. Ms. Aina has none yet.
  static const _teachers = [
    ('sample-ali', 'Mr.', 'Ali Contoh', ['5-bijak', '4-cerdik']),
    ('sample-tan', 'Ms.', 'Tan Contoh', ['5-mesra']),
    ('sample-siti', 'Mdm.', 'Siti Contoh', ['5-jujur', '4-mesra']),
    ('sample-jong', 'Mr.', 'Jong Contoh', ['4-setia']),
    ('sample-lina', 'Ms.', 'Lina Contoh', ['5-cerdik']),
    ('sample-ravi', 'Dr.', 'Ravi Contoh', ['5-setia']),
    ('sample-aina', 'Ms.', 'Aina Contoh', <String>[]),
  ];

  static final teachers = [
    for (final (id, title, name, classIds) in _teachers)
      Teacher(id: id, title: title, name: name, classIds: classIds),
  ];

  /// The class teacher of [classId]; null for 1 Amanah.
  static String? _teacherOf(String classId) => [
    for (final (id, _, _, classIds) in _teachers)
      if (classIds.contains(classId)) id,
  ].firstOrNull;

  /// (id, name, submitted today at h:m, already processed today).
  static const _today = [
    ('5-bijak', '5 Bijak', 7, 28, false),
    ('5-mesra', '5 Mesra', 7, 19, false),
    ('4-cerdik', '4 Cerdik', 7, 20, false),
    ('5-jujur', '5 Jujur', 7, 18, true),
    ('4-mesra', '4 Mesra', 7, 21, true),
    ('4-setia', '4 Setia', 7, 20, true),
  ];

  /// Assigned classes that have not submitted today.
  static const _missing = [('5-cerdik', '5 Cerdik'), ('5-setia', '5 Setia')];

  static const _names = [
    'Ahmad Faiz bin Rosli',
    'Aisyah binti Kamal',
    'Alvin Jong',
    'Amanda Ling',
    'Brandon anak Jimbun',
    'Chong Wei Jie',
    'Dayang Nur Syafiqah',
    'Elvina anak Sagang',
    'Faridah binti Osman',
    'Gabriel Lee',
    'Hazwan bin Hamdan',
    'Ivy Tiong',
    'Jessica anak Nyipa',
    'Kelvin Wong',
    'Lim Jia Hui',
    'Muhammad Hafiz bin Abdullah',
    'Nurul Aina binti Zulkifli',
    'Ong Kai Xin',
    'Priscilla anak Ugak',
    'Rachel Chai',
    'Siti Hajar binti Rahman',
    'Tan Mei Ling',
    'Vanessa Lau',
  ];

  static final classes = [
    for (final (id, name, _, _, _) in _today)
      SchoolClass(id: id, name: name, teacherId: _teacherOf(id)),
    for (final (id, name) in _missing)
      SchoolClass(id: id, name: name, teacherId: _teacherOf(id)),
    // No teacher yet, so no register is expected.
    const SchoolClass(id: '1-amanah', name: '1 Amanah'),
  ];

  static final students = [
    for (final (c, schoolClass) in classes.indexed)
      for (var i = 0; i < _names.length; i++)
        Student(
          id: '${schoolClass.id}-s${i + 1}',
          // Each class starts at a different name.
          name: _names[(i + c * 5) % _names.length],
          classId: schoolClass.id,
          guardianName: 'Guardian',
          guardianPhone: '+6012${1000000 + c * 1000 + i}',
        ),
  ];

  /// A sample register for [schoolClass]: mostly present, with two
  /// absences and one late arrival at positions that differ per class.
  static Map<String, AttendanceStatus> _entries(
    int c,
    SchoolClass schoolClass,
  ) {
    final roll = students.where((s) => s.classId == schoolClass.id).toList();
    final n = roll.length;
    return {
      for (final (i, student) in roll.indexed)
        student.id: i == (c * 3) % n || i == (c * 3 + 7) % n
            ? AttendanceStatus.absent
            : i == (c * 3 + 12) % n
            ? AttendanceStatus.late
            : AttendanceStatus.present,
    };
  }

  /// Registers for the day of [now] and the day before.
  static List<AttendanceRegister> registers(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    return [
      for (final (c, (id, name, hour, minute, processed)) in _today.indexed)
        AttendanceRegister(
          classId: id,
          className: name,
          date: today,
          teacherId: _teacherOf(id),
          entries: _entries(c, classes[c]),
          submittedAt: today.add(Duration(hours: hour, minutes: minute)),
          status: processed
              ? RegisterStatus.processed
              : RegisterStatus.submitted,
          processedAt: processed
              ? today.add(Duration(hours: 8, minutes: 5 + c))
              : null,
          processedBy: processed ? _admin : null,
        ),
      for (final (c, schoolClass) in classes.indexed)
        if (schoolClass.isAssigned)
          AttendanceRegister(
            classId: schoolClass.id,
            className: schoolClass.name,
            date: yesterday,
            teacherId: schoolClass.teacherId,
            entries: _entries(c + 1, schoolClass),
            submittedAt: yesterday.add(Duration(hours: 7, minutes: 15 + c)),
            status: RegisterStatus.processed,
            processedAt: yesterday.add(Duration(hours: 9, minutes: c)),
            processedBy: _admin,
          ),
    ];
  }
}

/// [ClassService] with the sample classes and students.
class MockClassService extends InMemoryClassService {
  MockClassService()
    : super(classes: MockAttendance.classes, students: MockAttendance.students);
}

/// [AttendanceService] with sample registers for today and yesterday.
/// "Done" and "Undo" work, but changes last only until the app restarts.
class MockAttendanceService extends InMemoryAttendanceService {
  MockAttendanceService({super.now})
    : super(registers: MockAttendance.registers((now ?? DateTime.now)()));
}

/// [TeacherService] with the sample teachers, assigning classes of
/// [classes] (the same sample classes the other screens show). Changes
/// last only until the app restarts.
class MockTeacherService extends InMemoryTeacherService {
  MockTeacherService({required super.classes})
    : super(teachers: MockAttendance.teachers);
}
