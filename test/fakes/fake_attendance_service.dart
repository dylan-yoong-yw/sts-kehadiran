import 'dart:async';

import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/services/attendance_service.dart';

/// In-memory [AttendanceService] controlled by the test.
///
/// Registers live in memory, so "Done" and "Undo" update every open
/// stream as Firestore would. On top of that the test can hold streams in
/// the loading state, make them fail, and slow down or fail writes.
class FakeAttendanceService extends InMemoryAttendanceService {
  FakeAttendanceService({super.registers, super.now});

  /// While true, new streams emit nothing, so the loading state shows.
  bool loading = false;

  /// When set, new streams fail with this error.
  Object? watchError;

  /// When set, writes wait for this to complete (to check the busy state).
  Completer<void>? writeGate;

  /// When set, writes fail with this error after [writeGate].
  Object? writeError;

  /// How many times each day's registers were requested.
  int dayRequests = 0;

  /// Days requested, as `yyyy-MM-dd`, in order.
  final requestedDays = <String>[];

  /// Register IDs marked processed, with the admin's uid.
  final processed = <(String, String)>[];

  /// Register IDs marked unprocessed.
  final unprocessed = <String>[];

  Stream<T>? _override<T>() {
    final error = watchError;
    if (error != null) return Stream.error(error);
    // A stream that never emits.
    if (loading) return StreamController<T>().stream;
    return null;
  }

  @override
  Stream<List<AttendanceRegister>> watchRegistersOn(DateTime day) {
    dayRequests++;
    requestedDays.add(AttendanceRegister.dateKey(day));
    return _override() ?? super.watchRegistersOn(day);
  }

  @override
  Stream<AttendanceRegister?> watchRegister(String id) =>
      _override() ?? super.watchRegister(id);

  Future<void> _write() async {
    await writeGate?.future;
    final error = writeError;
    if (error != null) throw error;
  }

  @override
  Future<void> markProcessed(String id, {required String adminUid}) async {
    await _write();
    processed.add((id, adminUid));
    await super.markProcessed(id, adminUid: adminUid);
  }

  @override
  Future<void> markUnprocessed(String id) async {
    await _write();
    unprocessed.add(id);
    await super.markUnprocessed(id);
  }
}
