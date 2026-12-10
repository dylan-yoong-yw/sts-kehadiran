import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/attendance_register.dart';
import 'live_store.dart';

/// The fields "Done" changes on `attendance/{id}` (FR-08). [at] is
/// `FieldValue.serverTimestamp()` in the app. Firestore rules allow an
/// admin to change only these three fields.
Map<String, Object> processedUpdate({
  required String adminUid,
  required Object at,
}) => {
  'status': RegisterStatus.processed.name,
  'processedAt': at,
  'processedBy': adminUid,
};

/// The fields "Undo" changes on `attendance/{id}`.
Map<String, Object?> unprocessedUpdate() => {
  'status': RegisterStatus.submitted.name,
  'processedAt': null,
  'processedBy': null,
};

/// Reads attendance registers and records the admin's processing (FR-05,
/// FR-08). Screens depend on this interface so tests and the in-app sample
/// can stand in for Firestore.
abstract class AttendanceService {
  /// The registers submitted for [day]; emits again whenever one is
  /// submitted, changed or processed.
  Stream<List<AttendanceRegister>> watchRegistersOn(DateTime day);

  /// The register with document ID [id]; emits null when it does not
  /// exist.
  Stream<AttendanceRegister?> watchRegister(String id);

  /// "Done": the admin [adminUid] has keyed register [id] into the school
  /// system.
  Future<void> markProcessed(String id, {required String adminUid});

  /// "Undo": register [id] has not been keyed in after all.
  Future<void> markUnprocessed(String id);
}

class FirestoreAttendanceService implements AttendanceService {
  FirestoreAttendanceService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _registers =>
      _db.collection('attendance');

  @override
  Stream<List<AttendanceRegister>> watchRegistersOn(DateTime day) => _registers
      .where('date', isEqualTo: AttendanceRegister.dateKey(day))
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

  @override
  Stream<AttendanceRegister?> watchRegister(String id) =>
      _registers.doc(id).snapshots().map((doc) {
        final data = doc.data();
        return data == null ? null : AttendanceRegister.fromMap(doc.id, data);
      });

  @override
  Future<void> markProcessed(String id, {required String adminUid}) =>
      _registers
          .doc(id)
          .update(
            processedUpdate(
              adminUid: adminUid,
              at: FieldValue.serverTimestamp(),
            ),
          );

  @override
  Future<void> markUnprocessed(String id) =>
      _registers.doc(id).update(unprocessedUpdate());
}

/// [AttendanceService] over registers held in memory, for the in-app
/// sample ([MockAttendanceService]) and tests. Processing times come from
/// [now].
class InMemoryAttendanceService with LiveStore implements AttendanceService {
  InMemoryAttendanceService({
    Iterable<AttendanceRegister> registers = const [],
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    for (final register in registers) {
      _registers[register.id] = register;
    }
  }

  final DateTime Function() _now;
  final _registers = <String, AttendanceRegister>{};

  /// Adds or replaces [register], as a teacher submitting would.
  void put(AttendanceRegister register) {
    _registers[register.id] = register;
    notifyChanged();
  }

  /// The register with [id], if any.
  AttendanceRegister? operator [](String id) => _registers[id];

  /// Every register held, in no particular order.
  Iterable<AttendanceRegister> get registers => _registers.values;

  @override
  Stream<List<AttendanceRegister>> watchRegistersOn(DateTime day) {
    final key = AttendanceRegister.dateKey(day);
    return live(
      () => [
        for (final register in _registers.values)
          if (AttendanceRegister.dateKey(register.date) == key) register,
      ],
    );
  }

  @override
  Stream<AttendanceRegister?> watchRegister(String id) =>
      live(() => _registers[id]);

  @override
  Future<void> markProcessed(String id, {required String adminUid}) async =>
      put(_existing(id).markedProcessed(by: adminUid, at: _now()));

  @override
  Future<void> markUnprocessed(String id) async =>
      put(_existing(id).markedUnprocessed());

  /// Like Firestore's update, fails when there is no such register.
  AttendanceRegister _existing(String id) =>
      _registers[id] ?? (throw StateError('No register $id'));
}
