import 'dart:async';

import 'package:sts_kehadiran/services/save_result.dart';
import 'package:sts_kehadiran/services/school_admin_service.dart';

/// In-memory [SchoolAdminService] controlled by the test.
///
/// Classes and students live in the given class store, shared with the
/// other screens as in the app. On top of that the test can slow down or
/// fail changes, and pretend the phone is offline.
class FakeSchoolAdminService extends InMemorySchoolAdminService {
  FakeSchoolAdminService({
    required super.classes,
    required super.attendance,
    required super.teachers,
    required super.currentUid,
    super.now,
  });

  /// When set, changes wait for this to complete (to check the busy state).
  Completer<void>? writeGate;

  /// When set, changes fail with this error after [writeGate].
  Object? writeError;

  /// While true, changes are saved but report [SaveResult.queued].
  bool offline = false;

  /// Changes accepted, in order, e.g. ('archive', 'student-id').
  final changes = <(String, String)>[];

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

  Future<({String id, SaveResult result})> _add(
    String kind,
    Future<({String id, SaveResult result})> Function() add,
  ) async {
    late String id;
    final result = await _write(kind, '', () async {
      final added = await add();
      id = added.id;
      return added.result;
    });
    changes.last = (kind, id);
    return (id: id, result: result);
  }

  @override
  Future<({String id, SaveResult result})> addClass(String name) =>
      _add('addClass', () => super.addClass(name));

  @override
  Future<SaveResult> renameClass(String classId, String name) =>
      _write('renameClass', classId, () => super.renameClass(classId, name));

  @override
  Future<({String id, SaveResult result})> addStudent(
    String classId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
  }) => _add(
    'addStudent',
    () => super.addStudent(
      classId,
      name: name,
      guardianName: guardianName,
      guardianPhone: guardianPhone,
    ),
  );

  @override
  Future<SaveResult> updateStudent(
    String studentId, {
    required String name,
    required String guardianName,
    required String guardianPhone,
  }) => _write(
    'update',
    studentId,
    () => super.updateStudent(
      studentId,
      name: name,
      guardianName: guardianName,
      guardianPhone: guardianPhone,
    ),
  );

  @override
  Future<SaveResult> archiveStudent(String studentId) =>
      _write('archive', studentId, () => super.archiveStudent(studentId));

  @override
  Future<SaveResult> restoreStudent(String studentId) =>
      _write('restore', studentId, () => super.restoreStudent(studentId));

  @override
  Future<void> deleteClass(String classId) =>
      _write('deleteClass', classId, () async {
        await super.deleteClass(classId);
        return SaveResult.sent;
      });

  @override
  Future<void> deleteStudent(String studentId) =>
      _write('deleteStudent', studentId, () async {
        await super.deleteStudent(studentId);
        return SaveResult.sent;
      });
}
