import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/attendance_register.dart';
import '../models/attendance_status.dart';
import '../models/school_class.dart';
import '../models/student.dart';
import 'attendance_service.dart';
import 'class_service.dart';
import 'current_uid.dart';
import 'save_result.dart';
import 'teacher_exceptions.dart';

/// The fields of a new register at `attendance/{classId}_{yyyy-MM-dd}`
/// (FR-03). [at] is `FieldValue.serverTimestamp()` in the app. Firestore
/// rules require exactly these fields.
Map<String, Object?> newRegisterFields({
  required String classId,
  required String className,
  required DateTime date,
  required String teacherId,
  required Map<String, AttendanceStatus> entries,
  required Object at,
}) => {
  'classId': classId,
  'className': className,
  'date': AttendanceRegister.dateKey(date),
  'teacherId': teacherId,
  'entries': {for (final e in entries.entries) e.key: e.value.name},
  'status': RegisterStatus.submitted.name,
  'submittedAt': at,
  'processedAt': null,
  'processedBy': null,
  'editedAt': null,
};

/// The marks to save when [entries], checked by [checkSubmission], replace
/// those of [existing]. Students who have left the class since (transferred,
/// FR-09, or archived) are not on the teacher's list, so [entries] lacks
/// them; their marks in [existing] are kept rather than dropped.
Map<String, AttendanceStatus> resubmittedEntries({
  required AttendanceRegister existing,
  required Map<String, AttendanceStatus> entries,
}) => {...existing.entries, ...entries};

/// The fields a resubmission of [entries] changes on [existing], a register
/// that is still "submitted" (FR-03 edit rule). Firestore rules allow only
/// these. Firestore replaces the whole `entries` map, so it must hold every
/// mark to keep ([resubmittedEntries]).
Map<String, Object> resubmitFields({
  required AttendanceRegister existing,
  required Map<String, AttendanceStatus> entries,
  required Object at,
}) => {
  'entries': {
    for (final e in resubmittedEntries(
      existing: existing,
      entries: entries,
    ).entries)
      e.key: e.value.name,
  },
  'submittedAt': at,
  'editedAt': at,
};

/// Checks a submission before it is written, throwing a
/// [TeacherDataException] when it must be refused:
///
/// - [NotYourClassException]: [schoolClass] is missing or [uid] is not its
///   class teacher;
/// - [RegisterValidationException.futureDate]: [date] is after [today],
///   both taken as calendar days on this device;
/// - [RegisterLockedException]: [existing] has been processed by the office;
/// - [RegisterValidationException]: an active student of [students] has no
///   mark, or a marked student is not in the class. A student [existing]
///   already has a mark for is accepted: they were in the class that day,
///   even if transferred since (FR-09).
void checkSubmission({
  required String classId,
  required SchoolClass? schoolClass,
  required String uid,
  required DateTime date,
  required DateTime today,
  required Iterable<Student> students,
  required Map<String, AttendanceStatus> entries,
  required AttendanceRegister? existing,
}) {
  if (schoolClass == null || schoolClass.teacherId != uid) {
    throw NotYourClassException(classId);
  }
  final day = DateTime(date.year, date.month, date.day);
  if (day.isAfter(DateTime(today.year, today.month, today.day))) {
    throw RegisterValidationException.futureDate;
  }
  if (existing != null && existing.isProcessed) {
    throw RegisterLockedException(existing.id);
  }
  final inClass = [
    for (final s in students)
      if (s.classId == classId) s,
  ];
  final missing = {
    for (final s in inClass)
      if (s.status == StudentStatus.active && !entries.containsKey(s.id)) s.id,
  };
  final known = {for (final s in inClass) s.id, ...?existing?.entries.keys};
  final unknown = {
    for (final id in entries.keys)
      if (!known.contains(id)) id,
  };
  if (unknown.isNotEmpty) {
    throw RegisterValidationException(
      'Some marked students are not in this class. '
      'Reload the list and try again.',
      unknownStudentIds: unknown,
      missingStudentIds: missing,
    );
  }
  if (missing.isNotEmpty) {
    throw RegisterValidationException(
      missing.length == 1
          ? '1 student has not been marked yet.'
          : '${missing.length} students have not been marked yet.',
      missingStudentIds: missing,
    );
  }
}

/// Takes attendance for the signed-in class teacher (FR-03) and reads
/// their classes' registers (FR-04, history).
///
/// Each class has one register per day, at the fixed document ID
/// `attendance/{classId}_{yyyy-MM-dd}`, so submitting again, or a retry
/// after a lost connection, never creates a second one.
///
/// Teacher screens depend on this interface so tests and the in-app sample
/// can stand in for Firestore.
abstract class RegisterService {
  /// [classId]'s register for the day of [date]; emits null while none has
  /// been submitted, and again whenever it changes (including the office
  /// processing it).
  Stream<AttendanceRegister?> watchRegister(String classId, DateTime date);

  /// [classId]'s registers in the month of [month], oldest first.
  Stream<List<AttendanceRegister>> watchRegisters(
    String classId,
    DateTime month,
  );

  /// Submits [classId]'s register for the day of [date], or replaces the
  /// marks of one already submitted (setting `editedAt`). Marks already in
  /// it for students who have left the class since are kept.
  ///
  /// [entries] must mark every active student of the class, and only
  /// students of the class. Throws a [TeacherDataException] (see
  /// [checkSubmission]); in particular [RegisterLockedException] once the
  /// office has processed the register.
  ///
  /// Works offline: returns [SaveResult.queued] when the change is saved on
  /// the phone but has not reached the server yet.
  Future<SaveResult> submitRegister(
    String classId,
    DateTime date,
    Map<String, AttendanceStatus> entries,
  );
}

/// First and last `yyyy-MM-dd` of [month]'s month.
(String, String) _monthRange(DateTime month) => (
  AttendanceRegister.dateKey(DateTime(month.year, month.month)),
  AttendanceRegister.dateKey(DateTime(month.year, month.month + 1, 0)),
);

class FirestoreRegisterService implements RegisterService {
  FirestoreRegisterService({
    FirebaseFirestore? firestore,
    CurrentUid? currentUid,
    DateTime Function()? now,
    this.sendWait = defaultSendWait,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _uid = currentUid ?? firebaseCurrentUid,
       _now = now ?? DateTime.now;

  final FirebaseFirestore _db;
  final CurrentUid _uid;
  final DateTime Function() _now;

  /// How long [submitRegister] waits for the server; see [sendOrQueue].
  final Duration sendWait;

  CollectionReference<Map<String, dynamic>> get _registers =>
      _db.collection('attendance');

  static AttendanceRegister? _read(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return data == null ? null : AttendanceRegister.fromMap(doc.id, data);
  }

  @override
  Stream<AttendanceRegister?> watchRegister(String classId, DateTime date) =>
      _registers
          .doc(AttendanceRegister.idFor(classId, date))
          .snapshots()
          .map(_read);

  @override
  Stream<List<AttendanceRegister>> watchRegisters(
    String classId,
    DateTime month,
  ) {
    final (first, last) = _monthRange(month);
    // Needs the composite index (classId, date) in firestore.indexes.json.
    return _registers
        .where('classId', isEqualTo: classId)
        .where('date', isGreaterThanOrEqualTo: first)
        .where('date', isLessThanOrEqualTo: last)
        .orderBy('date')
        .snapshots()
        .map((query) {
          final registers = <AttendanceRegister>[];
          for (final doc in query.docs) {
            try {
              registers.add(AttendanceRegister.fromMap(doc.id, doc.data()));
            } on FormatException catch (error) {
              debugPrint('Skipping register: ${error.message}');
            }
          }
          return registers;
        });
  }

  /// [ref] from the server, or from the phone's copy when offline; null
  /// when offline and the phone has no copy. Refused reads (another
  /// teacher's class) throw [NotYourClassException].
  Future<DocumentSnapshot<Map<String, dynamic>>?> _get(
    DocumentReference<Map<String, dynamic>> ref,
    String classId,
  ) async {
    try {
      return await ref.get();
    } on FirebaseException catch (error) {
      if (error.code == 'unavailable') return null;
      if (error.code == 'permission-denied') {
        throw NotYourClassException(classId);
      }
      rethrow;
    }
  }

  Future<List<Student>> _students(String classId) async {
    final QuerySnapshot<Map<String, dynamic>> query;
    try {
      query = await _db
          .collection('students')
          .where('classId', isEqualTo: classId)
          .get();
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        throw NotYourClassException(classId);
      }
      rethrow;
    }
    // Offline with nothing saved on the phone: the roll is unknown, not
    // empty.
    if (query.docs.isEmpty && query.metadata.isFromCache) {
      throw const NotAvailableOfflineException();
    }
    return [for (final doc in query.docs) ?_tryStudent(doc)];
  }

  static Student? _tryStudent(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    try {
      return Student.fromMap(doc.id, doc.data());
    } on FormatException {
      return null;
    }
  }

  @override
  Future<SaveResult> submitRegister(
    String classId,
    DateTime date,
    Map<String, AttendanceStatus> entries,
  ) async {
    final uid = _uid();
    // No transaction: transactions fail offline, and a submission made
    // without internet must still be saved (NFR-SUS-03). The fixed
    // document ID keeps it to one register per class per day, and the
    // rules refuse changes to a processed register on the server.
    final classDoc = await _get(
      _db.collection('classes').doc(classId),
      classId,
    );
    if (classDoc == null) throw const NotAvailableOfflineException();
    final classData = classDoc.data();
    final schoolClass = classData == null
        ? null
        : SchoolClass.fromMap(classId, classData);
    if (schoolClass == null || schoolClass.teacherId != uid) {
      throw NotYourClassException(classId);
    }
    final students = await _students(classId);
    final ref = _registers.doc(AttendanceRegister.idFor(classId, date));
    // Offline with no copy on the phone counts as not yet submitted.
    final registerDoc = await _get(ref, classId);
    final existing = registerDoc == null ? null : _read(registerDoc);

    checkSubmission(
      classId: classId,
      schoolClass: schoolClass,
      uid: uid,
      date: date,
      today: _now(),
      students: students,
      entries: entries,
      existing: existing,
    );

    final at = FieldValue.serverTimestamp();
    final write = existing == null
        ? ref.set(
            newRegisterFields(
              classId: classId,
              className: schoolClass.name,
              date: date,
              teacherId: uid,
              entries: entries,
              at: at,
            ),
          )
        : ref.update(
            resubmitFields(existing: existing, entries: entries, at: at),
          );
    return sendOrQueue(write, wait: sendWait);
  }
}

/// [RegisterService] over the registers of [attendance] and the classes
/// and students of [classes], for the in-app sample and tests. These are
/// the same stores the admin screens use, so a submission shows on the
/// admin's dashboard and their "Done" locks it. Times come from [now].
class InMemoryRegisterService implements RegisterService {
  InMemoryRegisterService({
    required this.attendance,
    required this.classes,
    required CurrentUid currentUid,
    DateTime Function()? now,
  }) : _uid = currentUid,
       _now = now ?? DateTime.now;

  final InMemoryAttendanceService attendance;
  final InMemoryClassService classes;
  final CurrentUid _uid;
  final DateTime Function() _now;

  @override
  Stream<AttendanceRegister?> watchRegister(String classId, DateTime date) =>
      attendance.watchRegister(AttendanceRegister.idFor(classId, date));

  @override
  Stream<List<AttendanceRegister>> watchRegisters(
    String classId,
    DateTime month,
  ) {
    final (first, last) = _monthRange(month);
    return attendance.live(() {
      final list = [
        for (final r in attendance.registers)
          if (r.classId == classId &&
              AttendanceRegister.dateKey(r.date).compareTo(first) >= 0 &&
              AttendanceRegister.dateKey(r.date).compareTo(last) <= 0)
            r,
      ];
      return list..sort((a, b) => a.date.compareTo(b.date));
    });
  }

  @override
  Future<SaveResult> submitRegister(
    String classId,
    DateTime date,
    Map<String, AttendanceStatus> entries,
  ) async {
    final uid = _uid();
    final now = _now();
    final schoolClass = classes[classId];
    final existing = attendance[AttendanceRegister.idFor(classId, date)];
    checkSubmission(
      classId: classId,
      schoolClass: schoolClass,
      uid: uid,
      date: date,
      today: now,
      students: classes.students,
      entries: entries,
      existing: existing,
    );
    attendance.put(
      existing?.resubmitted(
            entries: resubmittedEntries(existing: existing, entries: entries),
            at: now,
          ) ??
          AttendanceRegister(
            classId: classId,
            className: schoolClass!.name,
            date: date,
            teacherId: uid,
            entries: Map.unmodifiable(entries),
            submittedAt: now,
          ),
    );
    return SaveResult.sent;
  }
}
