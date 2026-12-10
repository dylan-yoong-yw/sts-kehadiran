import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/school_class.dart';
import 'class_service.dart';
import 'current_uid.dart';

/// The classes the signed-in teacher is class teacher of (FR-02, FR-03):
/// those whose `classes/{id}.teacherId` is the teacher's uid. That field is
/// the record of who takes a class; `users/{uid}.classIds` only mirrors it
/// (docs/data-model.md).
///
/// Teacher screens depend on this interface so tests and the in-app sample
/// can stand in for Firestore.
abstract class MyClassesService {
  /// The teacher's classes, by name; emits again when an admin assigns or
  /// removes one.
  Stream<List<SchoolClass>> watchMyClasses();
}

class FirestoreMyClassesService implements MyClassesService {
  FirestoreMyClassesService({
    FirebaseFirestore? firestore,
    CurrentUid? currentUid,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _uid = currentUid ?? firebaseCurrentUid;

  final FirebaseFirestore _db;
  final CurrentUid _uid;

  @override
  Stream<List<SchoolClass>> watchMyClasses() => _db
      .collection('classes')
      // Firestore rules let a teacher read only their own classes, so the
      // query must ask for exactly those.
      .where('teacherId', isEqualTo: _uid())
      .snapshots()
      .map(
        (query) => sortClasses(
          query.docs.map((doc) => SchoolClass.fromMap(doc.id, doc.data())),
        ),
      );
}

/// [MyClassesService] over the classes of [classes], for the in-app sample
/// and tests. It shares those classes with the admin screens, so an
/// assignment made there shows here at once.
class InMemoryMyClassesService implements MyClassesService {
  InMemoryMyClassesService({
    required this.classes,
    required CurrentUid currentUid,
  }) : _uid = currentUid;

  final InMemoryClassService classes;
  final CurrentUid _uid;

  @override
  Stream<List<SchoolClass>> watchMyClasses() {
    final uid = _uid();
    return classes.watchClasses().map(
      (all) => [
        for (final c in all)
          if (c.teacherId == uid) c,
      ],
    );
  }
}
