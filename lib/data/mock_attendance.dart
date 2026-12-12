import '../models/attendance_register.dart';
import '../models/attendance_status.dart';
import '../models/school_class.dart';
import '../models/student.dart';
import '../models/teacher.dart';
import '../services/attendance_service.dart';
import '../services/class_service.dart';
import '../services/my_classes_service.dart';
import '../services/register_service.dart';
import '../services/student_service.dart';
import '../services/teacher_service.dart';

/// Sample teachers, classes, students and registers, so the screens can be
/// used before teachers submit real registers (run without
/// `--dart-define=USE_FIRESTORE=true`).
///
/// Today matches the home screen's sample agenda: 3 registers awaiting
/// processing and 2 classes not yet submitted. Yesterday's registers are
/// all processed.
///
/// The teacher screens act as [sampleTeacherId], Mr. Ali, whoever signed
/// in: 5 Bijak and 4 Cerdik are submitted today and wait for the office
/// (so editing, and the lock after the admin's "Done", can be tried), and
/// 5 Cerdik has no register today (so a first submission can be tried).
abstract final class MockAttendance {
  static const _admin = 'sample-admin';

  /// The sample teacher the teacher screens act as: Mr. Ali.
  static const sampleTeacherId = 'sample-ali';

  /// Invented sample teachers, with the classes each is class teacher of.
  /// Ms. Lina and Ms. Aina have none yet.
  static const _teachers = [
    ('sample-ali', 'Mr.', 'Ali', ['5-bijak', '4-cerdik', '5-cerdik']),
    ('sample-tan', 'Ms.', 'Tan', ['5-mesra']),
    ('sample-siti', 'Mdm.', 'Siti', ['5-jujur', '4-mesra']),
    ('sample-jong', 'Mr.', 'Jong', ['4-setia']),
    ('sample-lina', 'Ms.', 'Lina', <String>[]),
    ('sample-ravi', 'Dr.', 'Ravi', ['5-setia']),
    ('sample-aina', 'Ms.', 'Aina', <String>[]),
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

  /// Invented students, each with an invented parent or guardian, in A-Z
  /// order. They are not real people.
  static const _people = [
    ('Ahmad Faiz bin Rosli', 'Rosli bin Hamid'),
    ('Aisyah binti Kamal', 'Kamal bin Yusof'),
    ('Alvin Jong', 'Jong Siew Ming'),
    ('Amanda Ling', 'Ling Mei Fong'),
    ('Arif Hakimi bin Salleh', 'Salleh bin Omar'),
    ('Bella Tiong', 'Tiong Hui Ling'),
    ('Brandon anak Jimbun', 'Jimbun anak Sagau'),
    ('Chong Wei Jie', 'Chong Kah Wai'),
    ('Clarissa anak Lawai', 'Lawai anak Ngelai'),
    ('Daniel Wee', 'Wee Chun Hock'),
    ('Dayang Nur Syafiqah', 'Salmah binti Ahmad'),
    ('Elvina anak Sagang', 'Sagang anak Bujang'),
    ('Emily Chua', 'Chua Lay Kim'),
    ('Farhan bin Zulkarnain', 'Zulkarnain bin Sulaiman'),
    ('Faridah binti Osman', 'Osman bin Jamil'),
    ('Gabriel Lee', 'Lee Chee Keong'),
    ('Grace anak Nyandang', 'Nyandang anak Entri'),
    ('Hannah Sim', 'Sim Ai Ling'),
    ('Hazwan bin Hamdan', 'Hamdan bin Musa'),
    ('Irfan bin Rashid', 'Rashid bin Bakar'),
    ('Ivy Tiong', 'Tiong Kah Seng'),
    ('Jason Ngu', 'Ngu Sing Hua'),
    ('Jessica anak Nyipa', 'Nyipa anak Gani'),
    ('Kelvin Wong', 'Wong Mei Yee'),
    ('Khairul Anwar bin Idris', 'Idris bin Mahmud'),
    ('Lim Jia Hui', 'Lim Boon Hock'),
    ('Liyana binti Saiful', 'Saiful bin Ramli'),
    ('Melissa anak Unting', 'Unting anak Jelani'),
    ('Muhammad Hafiz bin Abdullah', 'Abdullah bin Rahim'),
    ('Nicholas Ting', 'Ting Siew Lan'),
    ('Nurul Aina binti Zulkifli', 'Zulkifli bin Hassan'),
    ('Ong Kai Xin', 'Ong Teck Seng'),
    ('Priscilla anak Ugak', 'Ugak anak Linggi'),
    ('Puteri Balqis binti Azman', 'Azman bin Daud'),
    ('Qistina binti Firdaus', 'Firdaus bin Arshad'),
    ('Rachel Chai', 'Chai Lee Hua'),
    ('Raymond anak Bayang', 'Bayang anak Kanyan'),
    ('Sharon Kho', 'Kho Bee Lian'),
    ('Siti Hajar binti Rahman', 'Rahman bin Ali'),
    ('Tan Mei Ling', 'Tan Kok Wah'),
    ('Teo Zhi Hao', 'Teo Choon Seng'),
    ('Umairah binti Hisham', 'Hisham bin Karim'),
    ('Vanessa Lau', 'Lau Siew Ping'),
    ('Vincent anak Juing', 'Juing anak Mawang'),
    ('Wan Nur Iman binti Wan Azlan', 'Wan Azlan bin Wan Ahmad'),
    ('Winnie Yap', 'Yap Swee Lin'),
    ('Yong Jia Xuan', 'Yong Kim Chuan'),
    ('Yusri bin Mokhtar', 'Mokhtar bin Said'),
    ('Zachary Liew', 'Liew Sook Fun'),
    ('Zara Sofea binti Johari', 'Johari bin Talib'),
  ];

  /// How many active and archived students each class has. 5 Bijak has
  /// two who left the school; 1 Amanah has none yet. Every class with a
  /// teacher has at least 13, so each sample register has two absences
  /// and one late arrival at different students.
  static const _rollSizes = {
    '5-bijak': (active: 32, archived: 2),
    '5-mesra': (active: 24, archived: 0),
    '4-cerdik': (active: 27, archived: 0),
    '5-jujur': (active: 22, archived: 0),
    '4-mesra': (active: 26, archived: 0),
    '4-setia': (active: 20, archived: 0),
    '5-cerdik': (active: 25, archived: 0),
    '5-setia': (active: 23, archived: 0),
    '1-amanah': (active: 0, archived: 0),
  };

  static final classes = [
    for (final (id, name, _, _, _) in _today)
      SchoolClass(id: id, name: name, teacherId: _teacherOf(id)),
    for (final (id, name) in _missing)
      SchoolClass(id: id, name: name, teacherId: _teacherOf(id)),
    // No teacher yet, so no register is expected.
    const SchoolClass(id: '1-amanah', name: '1 Amanah'),
  ];

  /// Each class's students, picked from [_people] in steps of 3 from a
  /// different start, so classes differ and spread over the alphabet. The
  /// last few of a class are archived. Phone numbers are a run of zeros
  /// and a count, e.g. +60120000101, so they read as samples.
  static final students = [
    for (final (c, schoolClass) in classes.indexed)
      for (var i = 0; i < _rollSize(schoolClass.id); i++)
        _student(c, schoolClass.id, i),
  ];

  static int _rollSize(String classId) {
    final size = _rollSizes[classId]!;
    return size.active + size.archived;
  }

  static Student _student(int c, String classId, int i) {
    final (name, guardian) = _people[(c * 7 + i * 3) % _people.length];
    return Student(
      id: '$classId-s${i + 1}',
      name: name,
      classId: classId,
      guardianName: guardian,
      guardianPhone: '+6012000${(c * 100 + i + 1).toString().padLeft(4, '0')}',
      homeAddress:
          '${10 + i} Jalan Meranti ${c + 1}, Taman Desa, Kuching, Sarawak',
      status: i < _rollSizes[classId]!.active
          ? StudentStatus.active
          : StudentStatus.archived,
    );
  }

  /// A sample register for [schoolClass]'s active students: mostly
  /// present, with two absences and one late arrival at positions that
  /// differ per class.
  static Map<String, AttendanceStatus> _entries(
    int c,
    SchoolClass schoolClass,
  ) {
    final roll = students
        .where(
          (s) =>
              s.classId == schoolClass.id && s.status == StudentStatus.active,
        )
        .toList();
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

  /// Realistic sample check-in times for each student in a register.
  static Map<String, DateTime> _checkInTimes(
    int c,
    SchoolClass schoolClass,
    DateTime day,
  ) {
    final roll = students
        .where(
          (s) =>
              s.classId == schoolClass.id && s.status == StudentStatus.active,
        )
        .toList();
    return {
      for (final (i, student) in roll.indexed)
        student.id: day.add(
          Duration(hours: 7, minutes: 5 + (i * 7 + c * 3) % 35),
        ),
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
          checkInTimes: _checkInTimes(c, classes[c], today),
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
            checkInTimes: _checkInTimes(c + 1, schoolClass, yesterday),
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

/// [MyClassesService] for the sample teacher (Mr. Ali), over the same
/// sample classes the admin screens show.
class MockMyClassesService extends InMemoryMyClassesService {
  MockMyClassesService({required super.classes})
    : super(currentUid: () => MockAttendance.sampleTeacherId);
}

/// [RegisterService] for the sample teacher (Mr. Ali), over the same
/// sample registers and students the admin screens show: a submission
/// appears on the admin's dashboard, and the admin's "Done" locks it.
/// Changes last only until the app restarts.
class MockRegisterService extends InMemoryRegisterService {
  MockRegisterService({
    required super.attendance,
    required super.classes,
    super.now,
  }) : super(currentUid: () => MockAttendance.sampleTeacherId);
}

/// [StudentService] for the sample teacher (Mr. Ali), over the same sample
/// students the admin screens show. Changes last only until the app
/// restarts.
class MockStudentService extends InMemoryStudentService {
  MockStudentService({required super.classes, super.now})
    : super(currentUid: () => MockAttendance.sampleTeacherId);
}
