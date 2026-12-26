import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/transfer_hours.dart';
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
  /// and the time. Only the student changes: marks already taken, including
  /// today's, stay in the old class's registers. Only an admin may do this
  /// (firestore.rules).
  ///
  /// Throws a [StateError] when [now] is during school hours (see
  /// [isTransferAllowedAt]), so a transfer never affects attendance being
  /// taken that day.
  ///
  /// [currentUid] gives the admin's uid; it defaults to the Firebase user,
  /// and to none for the in-memory sample.
  static Future<void> transferStudent({
    required ClassService classService,
    required Student student,
    required SchoolClass toClass,
    required DateTime now,
    FirebaseFirestore? firestore,
    CurrentUid? currentUid,
  }) async {
    if (!isTransferAllowedAt(now)) throw StateError(transferHoursMessage);
    if (student.classId == toClass.id) {
      throw StateError('Student is already in ${toClass.name}.');
    }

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
      return;
    }

    final uid = (currentUid ?? firebaseCurrentUid)();
    final db = firestore ?? FirebaseFirestore.instance;
    final studentRef = db.collection('students').doc(student.id);
    final targetClassRef = db.collection('classes').doc(toClass.id);

    // Atomic Firestore transaction (all reads before all writes).
    await db.runTransaction((tx) async {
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

      tx.update(studentRef, {
        'classId': toClass.id,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': uid,
      });
    });
  }
}
