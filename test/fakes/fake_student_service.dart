import 'dart:async';

import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/services/save_result.dart';
import 'package:sts_kehadiran/services/student_service.dart';

/// In-memory [StudentService] controlled by the test.
///
/// Students live in the given class store, shared with the admin's screens
/// as in the app. On top of that the test can hold the list in the loading
/// state, make it fail, slow down or fail changes, and pretend the phone
/// is offline.
class FakeStudentService extends InMemoryStudentService {
  FakeStudentService({
    required super.classes,
    required super.currentUid,
    super.now,
  });

  /// While true, new streams emit nothing, so the loading state shows.
  bool loading = false;

  /// When set, new streams fail with this error.
  Object? watchError;

  /// When set, changes wait for this to complete (to check the busy state).
  Completer<void>? writeGate;

  /// When set, changes fail with this error after [writeGate].
  Object? writeError;

  /// While true, changes are saved but report [SaveResult.queued].
  bool offline = false;

  /// Changes accepted, in order, e.g. ('archive', 'student-id').
  final changes = <(String, String)>[];

  @override
  Stream<List<Student>> watchStudents(
    String classId, {
    bool includeArchived = false,
  }) {
    final error = watchError;
    if (error != null) return Stream.error(error);
    if (loading) return StreamController<List<Student>>().stream;
    return super.watchStudents(classId, includeArchived: includeArchived);
  }

  Future<SaveResult> _write(
    String kind,
    String id,
    Future<SaveResult> Function() change,
  ) async {
    await writeGate?.future;
    final error = writeError;
    if (error != null) throw error;
    final result = await change();
    changes.add((kind, id));
    return offline ? SaveResult.queued : result;
  }

  @override
  Future<({String id, SaveResult result})> addStudent(
    String classId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
    String homeAddress = '',
  }) async {
    late String id;
    final result = await _write('add', classId, () async {
      final added = await super.addStudent(
        classId,
        name: name,
        guardianName: guardianName,
        guardianPhone: guardianPhone,
        homeAddress: homeAddress,
      );
      id = added.id;
      return added.result;
    });
    return (id: id, result: result);
  }

  @override
  Future<SaveResult> updateStudent(
    String studentId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
    String homeAddress = '',
  }) => _write(
    'update',
    studentId,
    () => super.updateStudent(
      studentId,
      name: name,
      guardianName: guardianName,
      guardianPhone: guardianPhone,
      homeAddress: homeAddress,
    ),
  );

  @override
  Future<SaveResult> archiveStudent(String studentId) =>
      _write('archive', studentId, () => super.archiveStudent(studentId));

  @override
  Future<SaveResult> restoreStudent(String studentId) =>
      _write('restore', studentId, () => super.restoreStudent(studentId));
}
