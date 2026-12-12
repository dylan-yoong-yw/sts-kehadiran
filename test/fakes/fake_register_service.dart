import 'dart:async';

import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/attendance_status.dart';
import 'package:sts_kehadiran/services/register_service.dart';
import 'package:sts_kehadiran/services/save_result.dart';

/// In-memory [RegisterService] controlled by the test.
///
/// Registers live in the given attendance and class stores, shared with
/// the admin's services as in the app. On top of that the test can hold
/// streams in the loading state, make them fail, slow down or fail
/// submissions, and pretend the phone is offline.
class FakeRegisterService extends InMemoryRegisterService {
  FakeRegisterService({
    required super.attendance,
    required super.classes,
    required super.currentUid,
    super.now,
  });

  /// While true, new streams emit nothing, so the loading state shows.
  bool loading = false;

  /// When set, new streams fail with this error.
  Object? watchError;

  /// When set, submissions wait for this to complete (to check the busy
  /// state).
  Completer<void>? writeGate;

  /// When set, submissions fail with this error after [writeGate].
  Object? writeError;

  /// While true, submissions are saved but report [SaveResult.queued], as
  /// Firestore does without internet.
  bool offline = false;

  /// Submissions accepted, in order, as (classId, yyyy-MM-dd, entries).
  final submissions = <(String, String, Map<String, AttendanceStatus>)>[];

  Stream<T>? _override<T>() {
    final error = watchError;
    if (error != null) return Stream.error(error);
    if (loading) return StreamController<T>().stream;
    return null;
  }

  @override
  Stream<AttendanceRegister?> watchRegister(String classId, DateTime date) =>
      _override() ?? super.watchRegister(classId, date);

  @override
  Stream<List<AttendanceRegister>> watchRegisters(
    String classId,
    DateTime month,
  ) => _override() ?? super.watchRegisters(classId, month);

  @override
  Future<SaveResult> submitRegister(
    String classId,
    DateTime date,
    Map<String, AttendanceStatus> entries, {
    Map<String, DateTime> checkInTimes = const {},
  }) async {
    await writeGate?.future;
    final error = writeError;
    if (error != null) throw error;
    final result = await super.submitRegister(
      classId,
      date,
      entries,
      checkInTimes: checkInTimes,
    );
    submissions.add((classId, AttendanceRegister.dateKey(date), entries));
    return offline ? SaveResult.queued : result;
  }
}
