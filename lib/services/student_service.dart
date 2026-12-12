import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../core/validators.dart';
import '../models/school_class.dart';
import '../models/student.dart';
import 'class_service.dart';
import 'current_uid.dart';
import 'save_result.dart';
import 'teacher_exceptions.dart';

/// A student's details as entered by the teacher, checked and tidied: names
/// trimmed and the phone in the stored form (`+60…`).
typedef StudentDetails = ({
  String name,
  String guardianName,
  String guardianPhone,
});

/// Checks and tidies a student's details (FR-02). Throws a
/// [StudentValidationException] naming each field that is wrong.
StudentDetails checkStudentDetails({
  required String name,
  required String guardianName,
  required String guardianPhone,
}) {
  final errors = {
    'name': ?validateStudentName(name),
    'guardianName': ?validateGuardianName(guardianName),
    'guardianPhone': ?validateGuardianPhone(guardianPhone),
  };
  if (errors.isNotEmpty) throw StudentValidationException(errors);
  return (
    name: name.trim(),
    guardianName: guardianName.trim(),
    guardianPhone: normaliseMalaysianPhone(guardianPhone)!,
  );
}

/// The fields of a new `students/{id}`. [at] is
/// `FieldValue.serverTimestamp()` in the app. Firestore rules require
/// exactly these fields.
Map<String, Object> newStudentFields({
  required String classId,
  required StudentDetails details,
  String homeAddress = '',
  required String uid,
  required Object at,
}) => {
  'name': details.name,
  'classId': classId,
  'guardianName': details.guardianName,
  'guardianPhone': details.guardianPhone,
  'homeAddress': homeAddress.trim(),
  'status': StudentStatus.active.name,
  'updatedAt': at,
  'updatedBy': uid,
};

/// The fields an edit changes. Never `classId`: moving a student to
/// another class is the admin's transfer (FR-09).
Map<String, Object> studentDetailsUpdate({
  required StudentDetails details,
  String homeAddress = '',
  required String uid,
  required Object at,
}) => {
  'name': details.name,
  'guardianName': details.guardianName,
  'guardianPhone': details.guardianPhone,
  'homeAddress': homeAddress.trim(),
  'updatedAt': at,
  'updatedBy': uid,
};

/// The fields archiving or restoring changes.
Map<String, Object> studentStatusUpdate({
  required StudentStatus status,
  required String uid,
  required Object at,
}) => {'status': status.name, 'updatedAt': at, 'updatedBy': uid};

/// The class teacher's own students (FR-02, teacher side): list, add, edit,
/// archive and restore. Students are never deleted, so old registers still
/// show their names, and a teacher cannot move one to another class.
///
/// Every change records `updatedAt` and `updatedBy`. Changes work offline:
/// they return [SaveResult.queued] when saved on the phone but not yet on
/// the server.
///
/// Teacher screens depend on this interface so tests and the in-app sample
/// can stand in for Firestore.
abstract class StudentService {
  /// The students of [classId], by name: only active ones unless
  /// [includeArchived]. Emits again whenever one changes.
  Stream<List<Student>> watchStudents(
    String classId, {
    bool includeArchived = false,
  });

  /// Adds an active student to [classId], returning its new ID. Throws a
  /// [StudentValidationException] or [NotYourClassException].
  Future<({String id, SaveResult result})> addStudent(
    String classId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
    String homeAddress = '',
  });

  /// Changes a student's name and guardian. Throws a
  /// [StudentValidationException], [StudentNotFoundException] or
  /// [NotYourClassException].
  Future<SaveResult> updateStudent(
    String studentId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
    String homeAddress = '',
  });

  /// Marks the student as having left: hidden from new registers but kept.
  Future<SaveResult> archiveStudent(String studentId);

  /// Undoes [archiveStudent].
  Future<SaveResult> restoreStudent(String studentId);
}

List<Student> _visible(Iterable<Student> students, bool includeArchived) =>
    sortStudents(
      includeArchived
          ? students
          : students.where((s) => s.status == StudentStatus.active),
    );

class FirestoreStudentService implements StudentService {
  FirestoreStudentService({
    FirebaseFirestore? firestore,
    CurrentUid? currentUid,
    this.sendWait = defaultSendWait,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _uid = currentUid ?? firebaseCurrentUid;

  final FirebaseFirestore _db;
  final CurrentUid _uid;

  /// How long changes wait for the server; see [sendOrQueue].
  final Duration sendWait;

  CollectionReference<Map<String, dynamic>> get _students =>
      _db.collection('students');

  @override
  Stream<List<Student>> watchStudents(
    String classId, {
    bool includeArchived = false,
  }) => _students
      // Firestore rules let a teacher read only their own classes'
      // students, so the query must name the class. Archived students are
      // filtered here so a missing or mistyped status still shows.
      .where('classId', isEqualTo: classId)
      .snapshots()
      .map((query) {
        final students = <Student>[];
        for (final doc in query.docs) {
          try {
            students.add(Student.fromMap(doc.id, doc.data()));
          } on FormatException catch (error) {
            debugPrint('Skipping student: ${error.message}');
          }
        }
        return _visible(students, includeArchived);
      });

  /// [ref]'s data from the server, or from the phone's copy when offline.
  /// Throws [NotAvailableOfflineException] when offline with no copy, and
  /// [onDenied] when the rules refuse the read.
  Future<Map<String, dynamic>?> _read(
    DocumentReference<Map<String, dynamic>> ref,
    TeacherDataException onDenied,
  ) async {
    try {
      return (await ref.get()).data();
    } on FirebaseException catch (error) {
      if (error.code == 'unavailable') {
        throw const NotAvailableOfflineException();
      }
      if (error.code == 'permission-denied') throw onDenied;
      rethrow;
    }
  }

  Future<void> _checkOwns(String classId, String uid) async {
    final data = await _read(
      _db.collection('classes').doc(classId),
      NotYourClassException(classId),
    );
    if (data == null || SchoolClass.fromMap(classId, data).teacherId != uid) {
      throw NotYourClassException(classId);
    }
  }

  /// The student's document, after checking [uid] owns their class.
  Future<DocumentReference<Map<String, dynamic>>> _ownStudent(
    String studentId,
    String uid,
  ) async {
    final ref = _students.doc(studentId);
    // Refused means the student is in a class the teacher does not own,
    // which is not known here, hence the empty class ID.
    final data = await _read(ref, const NotYourClassException(''));
    if (data == null) throw StudentNotFoundException(studentId);
    final Student student;
    try {
      student = Student.fromMap(studentId, data);
    } on FormatException {
      throw StudentNotFoundException(studentId);
    }
    await _checkOwns(student.classId, uid);
    return ref;
  }

  @override
  Future<({String id, SaveResult result})> addStudent(
    String classId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
    String homeAddress = '',
  }) async {
    final details = checkStudentDetails(
      name: name,
      guardianName: guardianName,
      guardianPhone: guardianPhone,
    );
    final uid = _uid();
    await _checkOwns(classId, uid);
    // The ID is made on the phone, so it is known offline too.
    final ref = _students.doc();
    final result = await sendOrQueue(
      ref.set(
        newStudentFields(
          classId: classId,
          details: details,
          homeAddress: homeAddress,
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
    String homeAddress = '',
  }) async {
    final details = checkStudentDetails(
      name: name,
      guardianName: guardianName,
      guardianPhone: guardianPhone,
    );
    final uid = _uid();
    final ref = await _ownStudent(studentId, uid);
    return sendOrQueue(
      ref.update(
        studentDetailsUpdate(
          details: details,
          homeAddress: homeAddress,
          uid: uid,
          at: FieldValue.serverTimestamp(),
        ),
      ),
      wait: sendWait,
    );
  }

  Future<SaveResult> _setStatus(String studentId, StudentStatus status) async {
    final uid = _uid();
    final ref = await _ownStudent(studentId, uid);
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

/// [StudentService] over the students of [classes], for the in-app sample
/// and tests. They are the same students the admin screens show, so a
/// change here shows there at once. Times come from [now].
class InMemoryStudentService implements StudentService {
  InMemoryStudentService({
    required this.classes,
    required CurrentUid currentUid,
    DateTime Function()? now,
  }) : _uid = currentUid,
       _now = now ?? DateTime.now;

  final InMemoryClassService classes;
  final CurrentUid _uid;
  final DateTime Function() _now;
  var _nextId = 1;

  @override
  Stream<List<Student>> watchStudents(
    String classId, {
    bool includeArchived = false,
  }) => classes
      .watchStudents(classId)
      .map((students) => _visible(students, includeArchived));

  void _checkOwns(String classId, String uid) {
    if (classes[classId]?.teacherId != uid) {
      throw NotYourClassException(classId);
    }
  }

  Student _ownStudent(String studentId, String uid) {
    final student =
        classes.student(studentId) ??
        (throw StudentNotFoundException(studentId));
    _checkOwns(student.classId, uid);
    return student;
  }

  String _newId() {
    while (true) {
      final id = 'new-student-${_nextId++}';
      if (classes.student(id) == null) return id;
    }
  }

  Student _with(
    Student student, {
    StudentDetails? details,
    String? homeAddress,
    StudentStatus? status,
    required String uid,
  }) => Student(
    id: student.id,
    name: details?.name ?? student.name,
    classId: student.classId,
    guardianName: details?.guardianName ?? student.guardianName,
    guardianPhone: details?.guardianPhone ?? student.guardianPhone,
    homeAddress: homeAddress ?? student.homeAddress,
    status: status ?? student.status,
    updatedAt: _now(),
    updatedBy: uid,
  );

  @override
  Future<({String id, SaveResult result})> addStudent(
    String classId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
    String homeAddress = '',
  }) async {
    final details = checkStudentDetails(
      name: name,
      guardianName: guardianName,
      guardianPhone: guardianPhone,
    );
    final uid = _uid();
    _checkOwns(classId, uid);
    final id = _newId();
    classes.putStudent(
      _with(
        Student(id: id, name: details.name, classId: classId),
        details: details,
        homeAddress: homeAddress,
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
    String homeAddress = '',
  }) async {
    final details = checkStudentDetails(
      name: name,
      guardianName: guardianName,
      guardianPhone: guardianPhone,
    );
    final uid = _uid();
    final student = _ownStudent(studentId, uid);
    classes.putStudent(
      _with(student, details: details, homeAddress: homeAddress, uid: uid),
    );
    return SaveResult.sent;
  }

  Future<SaveResult> _setStatus(String studentId, StudentStatus status) async {
    final uid = _uid();
    final student = _ownStudent(studentId, uid);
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
