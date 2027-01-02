import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/validators.dart';
import '../models/school_class.dart';
import '../models/student.dart';
import 'attendance_service.dart';
import 'class_service.dart';
import 'current_uid.dart';
import 'save_result.dart';
import 'student_service.dart';
import 'teacher_exceptions.dart';
import 'teacher_service.dart';

/// [name] trimmed, after checking it is a valid class name not already
/// used by one of [existing] (ignoring case and surrounding spaces). The
/// class with ID [exceptId] (the one being renamed) is not counted, so it
/// can be renamed to a different case of its own name. Throws a
/// [ClassValidationException].
String checkClassName(
  String name,
  Iterable<SchoolClass> existing, {
  String? exceptId,
}) {
  final trimmed = name.trim();
  final problem = trimmed.isEmpty
      ? ClassNameProblem.empty
      : trimmed.length < minClassNameLength
      ? ClassNameProblem.tooShort
      : trimmed.length > maxClassNameLength
      ? ClassNameProblem.tooLong
      : isClassNameTaken(trimmed, existing, exceptId: exceptId)
      ? ClassNameProblem.duplicate
      : null;
  if (problem != null) throw ClassValidationException(problem);
  return trimmed;
}

/// Whether one of [existing], other than [exceptId], is already called
/// [name], ignoring case and surrounding spaces.
bool isClassNameTaken(
  String name,
  Iterable<SchoolClass> existing, {
  String? exceptId,
}) {
  final key = name.trim().toLowerCase();
  return existing.any(
    (c) => c.id != exceptId && c.name.trim().toLowerCase() == key,
  );
}

/// The admin's setting up of classes and their students (FR-02, admin
/// side): add, rename and delete classes, and add, edit, archive, restore
/// and delete the students of any class. Assigning class teachers is
/// [TeacherService].
///
/// Only classes and students added by mistake can be deleted: never one
/// with attendance records, since registers refer to them. New classes have no class teacher. Student changes record `updatedAt`
/// and `updatedBy` (the admin's uid), as the teacher's do, and never change
/// a student's class.
///
/// Changes other than deleting work offline: they return [SaveResult.queued] when saved on the
/// phone but not yet on the server. Admin screens depend on this interface
/// so tests and the in-app sample can stand in for Firestore.
abstract class SchoolAdminService {
  // TODO(FR-09 rework): add transferStudent(...) here when the transfer
  // feature is rewritten; until then it lives in RecordWriteService.

  /// Adds a class with no class teacher, returning its new ID. Throws a
  /// [ClassValidationException].
  Future<({String id, SaveResult result})> addClass(String name);

  /// Changes a class's name. Registers already saved keep the old name.
  /// Throws a [ClassValidationException] or [ClassNotFoundException].
  Future<SaveResult> renameClass(String classId, String name);

  /// Deletes a class with no attendance registers and no students, active
  /// or archived. Its class teacher, if any, loses it in the same step.
  /// Throws a [ClassInUseException], [ClassNotFoundException] or, offline,
  /// [DeleteNeedsInternetException].
  Future<void> deleteClass(String classId);

  /// Adds an active student to [classId], returning its new ID. Throws a
  /// [StudentValidationException] or [ClassNotFoundException].
  Future<({String id, SaveResult result})> addStudent(
    String classId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
  });

  /// Changes a student's name and guardian. Throws a
  /// [StudentValidationException], [StudentNotFoundException] or
  /// [StudentGraduatedException].
  Future<SaveResult> updateStudent(
    String studentId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
  });

  /// Marks the student as having left: hidden from new registers but kept.
  /// Throws a [StudentNotFoundException] or [StudentGraduatedException].
  Future<SaveResult> archiveStudent(String studentId);

  /// Undoes [archiveStudent]. Throws a [StudentNotFoundException] or
  /// [StudentGraduatedException].
  Future<SaveResult> restoreStudent(String studentId);

  /// Deletes a student who is not marked in any attendance register, of any
  /// class: a transferred student's marks stay in their old class's
  /// registers (FR-09). Throws a [StudentHasAttendanceException],
  /// [StudentNotFoundException] or, offline,
  /// [DeleteNeedsInternetException].
  Future<void> deleteStudent(String studentId);
}

class FirestoreSchoolAdminService implements SchoolAdminService {
  FirestoreSchoolAdminService({
    FirebaseFirestore? firestore,
    CurrentUid? currentUid,
    this.sendWait = defaultSendWait,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _uid = currentUid ?? firebaseCurrentUid;

  final FirebaseFirestore _db;
  final CurrentUid _uid;

  /// How long changes wait for the server; see [sendOrQueue].
  final Duration sendWait;

  CollectionReference<Map<String, dynamic>> get _classes =>
      _db.collection('classes');

  CollectionReference<Map<String, dynamic>> get _students =>
      _db.collection('students');

  CollectionReference<Map<String, dynamic>> get _registers =>
      _db.collection('attendance');

  /// Runs [read], which gets from the server or the phone's copy; throws
  /// [NotAvailableOfflineException] when offline with no copy.
  Future<T> _read<T>(Future<T> Function() read) async {
    try {
      return await read();
    } on FirebaseException catch (error) {
      if (error.code == 'unavailable') {
        throw const NotAvailableOfflineException();
      }
      rethrow;
    }
  }

  /// Every class, to check a name is not taken. Two admins adding the same
  /// name at the same moment could both succeed; the rules cannot stop it.
  Future<List<SchoolClass>> _allClasses() async {
    final query = await _read(_classes.get);
    return [
      for (final doc in query.docs) SchoolClass.fromMap(doc.id, doc.data()),
    ];
  }

  Future<void> _checkClassExists(String classId) async {
    final snapshot = await _read(_classes.doc(classId).get);
    if (!snapshot.exists) throw ClassNotFoundException(classId);
  }

  /// The student's document, after checking it exists and the student has
  /// not graduated.
  Future<DocumentReference<Map<String, dynamic>>> _changeableStudent(
    String studentId,
  ) async {
    final ref = _students.doc(studentId);
    final snapshot = await _read(ref.get);
    if (!snapshot.exists) throw StudentNotFoundException(studentId);
    if (StudentStatus.parse(snapshot.data()?['status']) ==
        StudentStatus.pastStudent) {
      throw StudentGraduatedException(studentId);
    }
    return ref;
  }

  @override
  Future<({String id, SaveResult result})> addClass(String name) async {
    final checked = checkClassName(name, await _allClasses());
    // The ID is made on the phone, so it is known offline too.
    final ref = _classes.doc();
    final result = await sendOrQueue(
      ref.set(SchoolClass(id: ref.id, name: checked).toMap()),
      wait: sendWait,
    );
    return (id: ref.id, result: result);
  }

  @override
  Future<SaveResult> renameClass(String classId, String name) async {
    final classes = await _allClasses();
    if (!classes.any((c) => c.id == classId)) {
      throw ClassNotFoundException(classId);
    }
    final checked = checkClassName(name, classes, exceptId: classId);
    return sendOrQueue(
      _classes.doc(classId).update({'name': checked}),
      wait: sendWait,
    );
  }

  @override
  Future<({String id, SaveResult result})> addStudent(
    String classId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
  }) async {
    final details = checkStudentDetails(
      name: name,
      guardianName: guardianName,
      guardianPhone: guardianPhone,
    );
    final uid = _uid();
    await _checkClassExists(classId);
    final ref = _students.doc();
    final result = await sendOrQueue(
      ref.set(
        newStudentFields(
          classId: classId,
          details: details,
          uid: uid,
          at: FieldValue.serverTimestamp(),
        ),
      ),
      wait: sendWait,
    );
    return (id: ref.id, result: result);
  }

  @override
  Future<SaveResult> updateStudent(
    String studentId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
  }) async {
    final details = checkStudentDetails(
      name: name,
      guardianName: guardianName,
      guardianPhone: guardianPhone,
    );
    final uid = _uid();
    final ref = await _changeableStudent(studentId);
    return sendOrQueue(
      ref.update(
        studentDetailsUpdate(
          details: details,
          uid: uid,
          at: FieldValue.serverTimestamp(),
        ),
      ),
      wait: sendWait,
    );
  }

  Future<SaveResult> _setStatus(String studentId, StudentStatus status) async {
    final uid = _uid();
    final ref = await _changeableStudent(studentId);
    return sendOrQueue(
      ref.update(
        studentStatusUpdate(
          status: status,
          uid: uid,
          at: FieldValue.serverTimestamp(),
        ),
      ),
      wait: sendWait,
    );
  }

  @override
  Future<SaveResult> archiveStudent(String studentId) =>
      _setStatus(studentId, StudentStatus.archived);

  @override
  Future<SaveResult> restoreStudent(String studentId) =>
      _setStatus(studentId, StudentStatus.active);

  /// Whether [query] matches anything on the server. Never answered from
  /// the phone's copy, which may not have every register.
  Future<bool> _anyOnServer(Query<Map<String, dynamic>> query) async {
    final found = await query
        .limit(1)
        .get(const GetOptions(source: Source.server));
    return found.docs.isNotEmpty;
  }

  /// Runs [delete]; throws [DeleteNeedsInternetException] when offline.
  Future<void> _online(Future<void> Function() delete) async {
    try {
      await delete();
    } on FirebaseException catch (error) {
      if (error.code == 'unavailable') {
        throw const DeleteNeedsInternetException();
      }
      rethrow;
    }
  }

  // The checks below are queries, which a transaction on the phone cannot
  // make, and the rules cannot make them either. A register submitted in
  // the moment between the check and the delete would be missed.

  @override
  Future<void> deleteClass(String classId) => _online(() async {
    if (await _anyOnServer(_registers.where('classId', isEqualTo: classId))) {
      throw ClassInUseException(classId, ClassInUse.registers);
    }
    if (await _anyOnServer(_students.where('classId', isEqualTo: classId))) {
      throw ClassInUseException(classId, ClassInUse.students);
    }
    // One transaction, so the class and its teacher's classIds change
    // together (docs/data-model.md). It fails offline rather than waiting
    // to be sent, when the checks above would be out of date.
    await _db.runTransaction((transaction) async {
      final ref = _classes.doc(classId);
      final data = (await transaction.get(ref)).data();
      if (data == null) throw ClassNotFoundException(classId);
      final teacherId = SchoolClass.fromMap(classId, data).teacherId;
      final teacher = teacherId == null
          ? null
          : await transaction.get(_db.collection('users').doc(teacherId));

      transaction.delete(ref);
      if (teacher != null && teacher.exists) {
        transaction.update(teacher.reference, {
          'classIds': FieldValue.arrayRemove([classId]),
        });
      }
    });
  });

  @override
  Future<void> deleteStudent(String studentId) => _online(() async {
    // Every register of every class, not only the student's class now.
    final marked = _registers.where(
      FieldPath(['entries', studentId]),
      isNull: false,
    );
    if (await _anyOnServer(marked)) {
      throw StudentHasAttendanceException(studentId);
    }
    // A transaction, so it fails offline rather than waiting to be sent,
    // when the check above would be out of date.
    await _db.runTransaction((transaction) async {
      final ref = _students.doc(studentId);
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) throw StudentNotFoundException(studentId);
      transaction.delete(ref);
    });
  });
}

/// [SchoolAdminService] over the classes and students of [classes], for
/// the in-app sample ([MockSchoolAdminService]) and tests. They are the
/// same classes and students every other screen shows, so a change here
/// shows there at once. Deleting checks the registers of [attendance] and
/// takes the class from its teacher in [teachers]. Times come from [now].
class InMemorySchoolAdminService implements SchoolAdminService {
  InMemorySchoolAdminService({
    required this.classes,
    required this.attendance,
    required this.teachers,
    required CurrentUid currentUid,
    DateTime Function()? now,
  }) : _uid = currentUid,
       _now = now ?? DateTime.now;

  final InMemoryClassService classes;
  final InMemoryAttendanceService attendance;
  final InMemoryTeacherService teachers;
  final CurrentUid _uid;
  final DateTime Function() _now;
  var _nextClassId = 1;
  var _nextStudentId = 1;

  String _newClassId() {
    while (true) {
      final id = 'new-class-${_nextClassId++}';
      if (classes[id] == null) return id;
    }
  }

  String _newStudentId() {
    while (true) {
      final id = 'admin-student-${_nextStudentId++}';
      if (classes.student(id) == null) return id;
    }
  }

  SchoolClass _existingClass(String classId) =>
      classes[classId] ?? (throw ClassNotFoundException(classId));

  Student _existingStudent(String studentId) =>
      classes.student(studentId) ?? (throw StudentNotFoundException(studentId));

  Student _changeableStudent(String studentId) {
    final student = _existingStudent(studentId);
    if (student.status == StudentStatus.pastStudent) {
      throw StudentGraduatedException(studentId);
    }
    return student;
  }

  Student _with(
    Student student, {
    StudentDetails? details,
    StudentStatus? status,
    required String uid,
  }) => Student(
    id: student.id,
    name: details?.name ?? student.name,
    classId: student.classId,
    guardianName: details?.guardianName ?? student.guardianName,
    guardianPhone: details?.guardianPhone ?? student.guardianPhone,
    status: status ?? student.status,
    updatedAt: _now(),
    updatedBy: uid,
  );

  @override
  Future<({String id, SaveResult result})> addClass(String name) async {
    final checked = checkClassName(name, classes.classes);
    final id = _newClassId();
    classes.putClass(SchoolClass(id: id, name: checked));
    return (id: id, result: SaveResult.sent);
  }

  @override
  Future<SaveResult> renameClass(String classId, String name) async {
    final schoolClass = _existingClass(classId);
    final checked = checkClassName(name, classes.classes, exceptId: classId);
    classes.putClass(
      SchoolClass(
        id: schoolClass.id,
        name: checked,
        teacherId: schoolClass.teacherId,
      ),
    );
    return SaveResult.sent;
  }

  @override
  Future<({String id, SaveResult result})> addStudent(
    String classId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
  }) async {
    final details = checkStudentDetails(
      name: name,
      guardianName: guardianName,
      guardianPhone: guardianPhone,
    );
    final uid = _uid();
    _existingClass(classId);
    final id = _newStudentId();
    classes.putStudent(
      _with(
        Student(id: id, name: details.name, classId: classId),
        details: details,
        status: StudentStatus.active,
        uid: uid,
      ),
    );
    return (id: id, result: SaveResult.sent);
  }

  @override
  Future<SaveResult> updateStudent(
    String studentId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
  }) async {
    final details = checkStudentDetails(
      name: name,
      guardianName: guardianName,
      guardianPhone: guardianPhone,
    );
    final uid = _uid();
    final student = _changeableStudent(studentId);
    classes.putStudent(_with(student, details: details, uid: uid));
    return SaveResult.sent;
  }

  Future<SaveResult> _setStatus(String studentId, StudentStatus status) async {
    final uid = _uid();
    final student = _changeableStudent(studentId);
    classes.putStudent(_with(student, status: status, uid: uid));
    return SaveResult.sent;
  }

  @override
  Future<SaveResult> archiveStudent(String studentId) =>
      _setStatus(studentId, StudentStatus.archived);

  @override
  Future<SaveResult> restoreStudent(String studentId) =>
      _setStatus(studentId, StudentStatus.active);

  @override
  Future<void> deleteClass(String classId) async {
    _existingClass(classId);
    if (attendance.registers.any((r) => r.classId == classId)) {
      throw ClassInUseException(classId, ClassInUse.registers);
    }
    if (classes.students.any((s) => s.classId == classId)) {
      throw ClassInUseException(classId, ClassInUse.students);
    }
    await teachers.removeClassTeacher(classId);
    classes.removeClass(classId);
  }

  @override
  Future<void> deleteStudent(String studentId) async {
    _existingStudent(studentId);
    if (attendance.registers.any((r) => r.entries.containsKey(studentId))) {
      throw StudentHasAttendanceException(studentId);
    }
    classes.removeStudent(studentId);
  }
}
