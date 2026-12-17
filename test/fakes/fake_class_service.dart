import 'dart:async';

import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/services/class_service.dart';

/// In-memory [ClassService] controlled by the test: it can hold streams in
/// the loading state or make them fail.
class FakeClassService extends InMemoryClassService {
  FakeClassService({super.classes, super.students});

  /// While true, new streams emit nothing, so the loading state shows.
  bool loading = false;

  /// When set, new streams fail with this error.
  Object? watchError;

  Stream<T>? _override<T>() {
    final error = watchError;
    if (error != null) return Stream.error(error);
    if (loading) return StreamController<T>().stream;
    return null;
  }

  @override
  Stream<List<SchoolClass>> watchClasses() =>
      _override() ?? super.watchClasses();

  @override
  Stream<List<Student>> watchStudents(String classId) =>
      _override() ?? super.watchStudents(classId);

  @override
  Stream<Map<String, int>> watchActiveStudentCounts() =>
      _override() ?? super.watchActiveStudentCounts();
}
