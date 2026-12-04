import 'dart:async';

import 'package:sts_kehadiran/models/teacher.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';

/// In-memory [TeacherService] controlled by the test.
///
/// Teachers live in memory and assignments update the given class service,
/// as Firestore would. On top of that the test can hold the teacher list in
/// the loading state, make it fail, and slow down or fail saves.
class FakeTeacherService extends InMemoryTeacherService {
  FakeTeacherService({required super.classes, super.teachers});

  /// While true, new streams emit nothing, so the loading state shows.
  bool loading = false;

  /// When set, new streams fail with this error.
  Object? watchError;

  /// When set, saves wait for this to complete (to check the busy state).
  Completer<void>? writeGate;

  /// When set, saves fail with this error after [writeGate].
  Object? writeError;

  /// Assignments saved, as (classId, teacherId).
  final assigned = <(String, String)>[];

  /// Class IDs whose class teacher was removed.
  final removed = <String>[];

  @override
  Stream<List<Teacher>> watchTeachers() {
    final error = watchError;
    if (error != null) return Stream.error(error);
    if (loading) return StreamController<List<Teacher>>().stream;
    return super.watchTeachers();
  }

  Future<void> _write() async {
    await writeGate?.future;
    final error = writeError;
    if (error != null) throw error;
  }

  @override
  Future<void> assignClassTeacher({
    required String classId,
    required String teacherId,
  }) async {
    await _write();
    await super.assignClassTeacher(classId: classId, teacherId: teacherId);
    assigned.add((classId, teacherId));
  }

  @override
  Future<void> removeClassTeacher(String classId) async {
    await _write();
    await super.removeClassTeacher(classId);
    removed.add(classId);
  }
}
