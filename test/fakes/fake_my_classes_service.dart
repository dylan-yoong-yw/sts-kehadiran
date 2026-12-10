import 'dart:async';

import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/services/my_classes_service.dart';

/// In-memory [MyClassesService] controlled by the test: it can hold the
/// list in the loading state or make it fail.
class FakeMyClassesService extends InMemoryMyClassesService {
  FakeMyClassesService({required super.classes, required super.currentUid});

  /// While true, new streams emit nothing, so the loading state shows.
  bool loading = false;

  /// When set, new streams fail with this error.
  Object? watchError;

  @override
  Stream<List<SchoolClass>> watchMyClasses() {
    final error = watchError;
    if (error != null) return Stream.error(error);
    if (loading) return StreamController<List<SchoolClass>>().stream;
    return super.watchMyClasses();
  }
}
