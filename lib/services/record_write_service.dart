import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/attendance_register.dart';
import '../models/attendance_status.dart';
import '../models/school_class.dart';
import '../models/student.dart';
import 'attendance_service.dart';
import 'class_service.dart';
import 'current_uid.dart';

/// Writes daily attendance registers (FR-03) and student transfers (FR-09)
/// on top of the existing [AttendanceService] and [ClassService] without
/// altering those shared interfaces or breaking existing screens/tests.
abstract final class RecordWriteService {
  /// Submits or updates a class's daily register (FR-03). Throws [StateError]
  /// if an admin has already processed that register.
  static Future<void> submitRegister({
    required AttendanceService attendanceService,
    required String classId,
    required String className,
    required DateTime date,
    required String teacherId,
    required Map<String, AttendanceStatus> entries,
    FirebaseFirestore? firestore,
  }) async {
    final day = DateTime(date.year, date.month, date.day);
    final id = AttendanceRegister.idFor(classId, day);

    if (attendanceService is InMemoryAttendanceService) {
      if (attendanceService[id]?.isProcessed ?? false) {
        throw StateError(
          'This register has already been processed by an admin.',
        );
      }
      attendanceService.put(
        AttendanceRegister(
          classId: classId,
          className: className,
          date: day,
          teacherId: teacherId,
          entries: Map.unmodifiable(entries),
          status: RegisterStatus.submitted,
          submittedAt: DateTime.now(),
        ),
      );
      return;
    }

    final db = firestore ?? FirebaseFirestore.instance;
    final docRef = db.collection('attendance').doc(id);
    await db.runTransaction((tx) async {
      final snap = await tx.get(docRef);
      if (snap.exists &&
          RegisterStatus.parse(snap.data()?['status']) ==
              RegisterStatus.processed) {
        throw StateError(
          'This register has already been processed by an admin.',
        );
      }
      tx.set(docRef, {
        'classId': classId,
        'className': className,
        'date': AttendanceRegister.dateKey(day),
        'teacherId': teacherId,
        'entries': {for (final e in entries.entries) e.key: e.value.name},
        'status': RegisterStatus.submitted.name,
        'submittedAt': FieldValue.serverTimestamp(),
        'processedAt': null,
        'processedBy': null,
      });
    });
  }

  /// Transfers [student] to [toClass] (FR-09), recording the admin's uid
  /// and the time, and, if [moveTodayAttendance], moves their mark in
  /// [date]'s register along with them. Returns true if a mark was moved.
  ///
  /// A mark moves only when both classes' registers for [date] are
  /// submitted and not yet processed, the old one has a mark for the
  /// student and the new one has none. Otherwise it stays where it is, so a
  /// mark is never lost or overwritten. Only an admin may do this
  /// (firestore.rules).
  ///
  /// [currentUid] gives the admin's uid; it defaults to the Firebase user,
  /// and to none for the in-memory sample.
  static Future<bool> transferStudent({
    required ClassService classService,
    required AttendanceService attendanceService,
    required Student student,
    required SchoolClass toClass,
    required bool moveTodayAttendance,
    required DateTime date,
    FirebaseFirestore? firestore,
    CurrentUid? currentUid,
  }) async {
    if (student.classId == toClass.id) {
      throw StateError('Student is already in ${toClass.name}.');
    }

    final day = DateTime(date.year, date.month, date.day);
    final fromId = AttendanceRegister.idFor(student.classId, day);
    final toId = AttendanceRegister.idFor(toClass.id, day);

    if (classService is InMemoryClassService) {
      if (classService[toClass.id] == null) {
        throw StateError('Destination class no longer exists.');
      }
      classService.putStudent(
        Student(
          id: student.id,
          name: student.name,
          classId: toClass.id,
          guardianName: student.guardianName,
          guardianPhone: student.guardianPhone,
          status: student.status,
          updatedAt: DateTime.now(),
          updatedBy: currentUid?.call(),
        ),
      );

      if (moveTodayAttendance &&
          attendanceService is InMemoryAttendanceService) {
        return _moveInMemoryMark(
          attendanceService,
          studentId: student.id,
          fromId: fromId,
          toId: toId,
        );
      }
      return false;
    }

    final uid = (currentUid ?? firebaseCurrentUid)();
    final db = firestore ?? FirebaseFirestore.instance;
    final studentRef = db.collection('students').doc(student.id);
    final targetClassRef = db.collection('classes').doc(toClass.id);
    final fromRegRef = db.collection('attendance').doc(fromId);
    final toRegRef = db.collection('attendance').doc(toId);

    // Atomic Firestore transaction (all reads before all writes).
    return db.runTransaction((tx) async {
      final studentSnap = await tx.get(studentRef);
      if (!studentSnap.exists) {
        throw StateError('Student record no longer exists.');
      }
      final targetClassSnap = await tx.get(targetClassRef);
      if (!targetClassSnap.exists) {
        throw StateError('Destination class no longer exists.');
      }
      if (studentSnap.data()?['classId'] == toClass.id) {
        throw StateError('Student is already in ${toClass.name}.');
      }

      final fromSnap = moveTodayAttendance ? await tx.get(fromRegRef) : null;
      final toSnap = moveTodayAttendance ? await tx.get(toRegRef) : null;

      tx.update(studentRef, {
        'classId': toClass.id,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': uid,
      });

      final mark = _markToMove(
        student.id,
        from: _registerOf(fromSnap),
        to: _registerOf(toSnap),
      );
      if (mark == null) return false;
      tx.update(fromRegRef, {'entries.${student.id}': FieldValue.delete()});
      tx.update(toRegRef, {'entries.${student.id}': mark.name});
      return true;
    });
  }

  static AttendanceRegister? _registerOf(
    DocumentSnapshot<Map<String, dynamic>>? snapshot,
  ) {
    final data = snapshot?.data();
    return snapshot == null || data == null
        ? null
        : AttendanceRegister.fromMap(snapshot.id, data);
  }

  /// [studentId]'s mark to move from register [from] to register [to], or
  /// null to leave it where it is (see [transferStudent]).
  static AttendanceStatus? _markToMove(
    String studentId, {
    required AttendanceRegister? from,
    required AttendanceRegister? to,
  }) {
    if (from == null || to == null || from.isProcessed || to.isProcessed) {
      return null;
    }
    if (to.entries.containsKey(studentId)) return null;
    return from.entries[studentId];
  }

  static bool _moveInMemoryMark(
    InMemoryAttendanceService service, {
    required String studentId,
    required String fromId,
    required String toId,
  }) {
    final fromReg = service[fromId];
    final toReg = service[toId];
    final mark = _markToMove(studentId, from: fromReg, to: toReg);
    if (mark == null || fromReg == null || toReg == null) return false;

    service.put(
      _withEntries(fromReg, Map.of(fromReg.entries)..remove(studentId)),
    );
    service.put(_withEntries(toReg, Map.of(toReg.entries)..[studentId] = mark));
    return true;
  }

  /// [register] with only its marks replaced by [entries].
  static AttendanceRegister _withEntries(
    AttendanceRegister register,
    Map<String, AttendanceStatus> entries,
  ) => AttendanceRegister(
    classId: register.classId,
    className: register.className,
    date: register.date,
    teacherId: register.teacherId,
    entries: Map.unmodifiable(entries),
    status: register.status,
    submittedAt: register.submittedAt,
    processedAt: register.processedAt,
    processedBy: register.processedBy,
    editedAt: register.editedAt,
  );
}
