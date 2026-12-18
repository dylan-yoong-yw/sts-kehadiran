import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/validators.dart';
import '../models/school_class.dart';
import '../models/student.dart';
import 'class_service.dart';
import 'current_uid.dart';
import 'save_result.dart';
import 'student_service.dart';
import 'teacher_exceptions.dart';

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
/// side): add and rename classes, and add, edit, archive and restore the
/// students of any class. Assigning class teachers is [TeacherService].
///
/// Classes and students are never deleted, since registers refer to them.
/// New classes have no class teacher. Student changes record `updatedAt`
/// and `updatedBy` (the admin's uid), as the teacher's do, and never change
/// a student's class.
///
/// Changes work offline: they return [SaveResult.queued] when saved on the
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

  /// Adds an active student to [classId], returning its new ID. Throws a
  /// [StudentValidationException] or [ClassNotFoundException].
  Future<({String id, SaveResult result})> addStudent(
    String classId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
  });

  /// Changes a student's name and guardian. Throws a
  /// [StudentValidationException] or [StudentNotFoundException].
  Future<SaveResult> updateStudent(
    String studentId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
  });

  /// Marks the student as having left: hidden from new registers but kept.
  /// Throws a [StudentNotFoundException].
  Future<SaveResult> archiveStudent(String studentId);

  /// Undoes [archiveStudent]. Throws a [StudentNotFoundException].
  Future<SaveResult> restoreStudent(String studentId);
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

  /// The student's document, after checking it exists.
  Future<DocumentReference<Map<String, dynamic>>> _existingStudent(
    String studentId,
  ) async {
    final ref = _students.doc(studentId);
    final snapshot = await _read(ref.get);
    if (!snapshot.exists) throw StudentNotFoundException(studentId);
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
    final ref = await _existingStudent(studentId);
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
    final ref = await _existingStudent(studentId);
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
}

/// [SchoolAdminService] over the classes and students of [classes], for
/// the in-app sample ([MockSchoolAdminService]) and tests. They are the
/// same classes and students every other screen shows, so a change here
/// shows there at once. Times come from [now].
class InMemorySchoolAdminService implements SchoolAdminService {
  InMemorySchoolAdminService({
    required this.classes,
    required CurrentUid currentUid,
    DateTime Function()? now,
  }) : _uid = currentUid,
       _now = now ?? DateTime.now;

  final InMemoryClassService classes;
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
    final student = _existingStudent(studentId);
    classes.putStudent(_with(student, details: details, uid: uid));
    return SaveResult.sent;
  }

  Future<SaveResult> _setStatus(String studentId, StudentStatus status) async {
    final uid = _uid();
    final student = _existingStudent(studentId);
    classes.putStudent(_with(student, status: status, uid: uid));
    return SaveResult.sent;
  }

  @override
  Future<SaveResult> archiveStudent(String studentId) =>
      _setStatus(studentId, StudentStatus.archived);

  @override
  Future<SaveResult> restoreStudent(String studentId) =>
      _setStatus(studentId, StudentStatus.active);
}
