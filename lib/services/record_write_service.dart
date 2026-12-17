import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/attendance_register.dart';
import '../models/attendance_status.dart';
import '../models/school_class.dart';
import '../models/student.dart';
import 'attendance_service.dart';
import 'class_service.dart';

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

  /// Transfers [student] to [toClass] (FR-09), and optionally moves today's
  /// unprocessed attendance mark along with them. Returns true if an
  /// unprocessed attendance mark for [date] was also moved.
  static Future<bool> transferStudent({
    required ClassService classService,
    required AttendanceService attendanceService,
    required Student student,
    required SchoolClass toClass,
    required bool moveTodayAttendance,
    required DateTime date,
    FirebaseFirestore? firestore,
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

      tx.update(studentRef, {'classId': toClass.id});

      var movedMark = false;
      final fromData = fromSnap?.data();
      if (fromSnap != null && fromData != null) {
        final fromReg = AttendanceRegister.fromMap(fromSnap.id, fromData);
        final mark = fromReg.entries[student.id];
        if (!fromReg.isProcessed && mark != null) {
          tx.update(fromRegRef, {'entries.${student.id}': FieldValue.delete()});
          final toData = toSnap?.data();
          if (toSnap != null && toData != null) {
            final toReg = AttendanceRegister.fromMap(toSnap.id, toData);
            if (!toReg.isProcessed) {
              tx.update(toRegRef, {'entries.${student.id}': mark.name});
            }
          }
          movedMark = true;
        }
      }
      return movedMark;
    });
  }

  static bool _moveInMemoryMark(
    InMemoryAttendanceService service, {
    required String studentId,
    required String fromId,
    required String toId,
  }) {
    final fromReg = service[fromId];
    if (fromReg == null || fromReg.isProcessed) return false;
    final mark = fromReg.entries[studentId];
    if (mark == null) return false;

    final nextFromEntries = Map<String, AttendanceStatus>.from(fromReg.entries)
      ..remove(studentId);
    service.put(
      AttendanceRegister(
        classId: fromReg.classId,
        className: fromReg.className,
        date: fromReg.date,
        teacherId: fromReg.teacherId,
        entries: Map.unmodifiable(nextFromEntries),
        status: fromReg.status,
        submittedAt: fromReg.submittedAt,
        processedAt: fromReg.processedAt,
        processedBy: fromReg.processedBy,
      ),
    );

    final toReg = service[toId];
    if (toReg != null && !toReg.isProcessed) {
      final nextToEntries = Map<String, AttendanceStatus>.from(toReg.entries)
        ..[studentId] = mark;
      service.put(
        AttendanceRegister(
          classId: toReg.classId,
          className: toReg.className,
          date: toReg.date,
          teacherId: toReg.teacherId,
          entries: Map.unmodifiable(nextToEntries),
          status: toReg.status,
          submittedAt: toReg.submittedAt,
          processedAt: toReg.processedAt,
          processedBy: toReg.processedBy,
        ),
      );
    }
    return true;
  }
}
