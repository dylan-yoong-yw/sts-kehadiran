import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/school_class.dart';
import '../models/teacher.dart';
import '../models/user_profile.dart';
import 'class_service.dart';
import 'live_store.dart';

/// Why an assignment could not be saved, in words for the admin.
class AssignmentException implements Exception {
  const AssignmentException(this.message);

  final String message;

  static const classGone = AssignmentException(
    'This class no longer exists. Choose another class.',
  );
  static const teacherGone = AssignmentException(
    'This teacher’s account is no longer available. Choose another teacher.',
  );

  @override
  String toString() => 'AssignmentException: $message';
}

/// Lists teachers and assigns class teachers (FR-01). Each class has at most
/// one class teacher; a teacher may have several classes.
///
/// `classes/{id}.teacherId` and `users/{uid}.classIds` always change
/// together (docs/data-model.md). Screens depend on this interface so tests
/// and the in-app sample can stand in for Firestore.
abstract class TeacherService {
  /// Users with role "teacher", by name; emits again whenever one changes.
  Stream<List<Teacher>> watchTeachers();

  /// Makes [teacherId] the class teacher of [classId], replacing the
  /// previous class teacher, who loses the class. Throws an
  /// [AssignmentException] if the class or teacher no longer exists.
  Future<void> assignClassTeacher({
    required String classId,
    required String teacherId,
  });

  /// Leaves [classId] with no class teacher; its teacher loses the class.
  /// Does nothing if it has none. Throws an [AssignmentException] if the
  /// class no longer exists.
  Future<void> removeClassTeacher(String classId);
}

List<Teacher> _sorted(Iterable<Teacher> teachers) => teachers.toList()
  ..sort(
    (a, b) =>
        a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
  );

class FirestoreTeacherService implements TeacherService {
  FirestoreTeacherService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  DocumentReference<Map<String, dynamic>> _class(String id) =>
      _db.collection('classes').doc(id);

  @override
  Stream<List<Teacher>> watchTeachers() => _users
      // Firestore rules let admins read only teachers, so the query must
      // ask for exactly those.
      .where('role', isEqualTo: UserRole.teacher.name)
      .snapshots()
      .map(
        (query) => _sorted(
          query.docs.map((doc) => Teacher.fromMap(doc.id, doc.data())),
        ),
      );

  /// The class's current teacher, read inside [transaction].
  Future<String?> _currentTeacher(
    Transaction transaction,
    String classId,
  ) async {
    final snapshot = await transaction.get(_class(classId));
    final data = snapshot.data();
    if (data == null) throw AssignmentException.classGone;
    return SchoolClass.fromMap(classId, data).teacherId;
  }

  /// [uid]'s profile reference, read inside [transaction]; null when the
  /// profile has been deleted.
  Future<DocumentReference<Map<String, dynamic>>?> _existingUser(
    Transaction transaction,
    String uid,
  ) async {
    final snapshot = await transaction.get(_users.doc(uid));
    return snapshot.exists ? snapshot.reference : null;
  }

  @override
  Future<void> assignClassTeacher({
    required String classId,
    required String teacherId,
  }) => _db.runTransaction((transaction) async {
    // All reads come before any write, as transactions require.
    final previousId = await _currentTeacher(transaction, classId);
    final teacher = await transaction.get(_users.doc(teacherId));
    if (UserRole.parse(teacher.data()?['role']) != UserRole.teacher) {
      throw AssignmentException.teacherGone;
    }
    final previous = previousId == null || previousId == teacherId
        ? null
        : await _existingUser(transaction, previousId);

    transaction.update(_class(classId), {'teacherId': teacherId});
    // Also repairs a profile that had lost the class.
    transaction.update(teacher.reference, {
      'classIds': FieldValue.arrayUnion([classId]),
    });
    if (previous != null) {
      transaction.update(previous, {
        'classIds': FieldValue.arrayRemove([classId]),
      });
    }
  });

  @override
  Future<void> removeClassTeacher(String classId) =>
      _db.runTransaction((transaction) async {
        final previousId = await _currentTeacher(transaction, classId);
        if (previousId == null) return;
        final previous = await _existingUser(transaction, previousId);

        transaction.update(_class(classId), {'teacherId': null});
        if (previous != null) {
          transaction.update(previous, {
            'classIds': FieldValue.arrayRemove([classId]),
          });
        }
      });
}

/// [TeacherService] over teachers held in memory and the classes of
/// [classes], for the in-app sample ([MockTeacherService]) and tests.
/// Changing a class teacher updates [classes] too, so every screen that
/// lists classes sees it.
class InMemoryTeacherService with LiveStore implements TeacherService {
  InMemoryTeacherService({
    required this.classes,
    Iterable<Teacher> teachers = const [],
  }) {
    for (final teacher in teachers) {
      _teachers[teacher.id] = teacher;
    }
  }

  final InMemoryClassService classes;
  final _teachers = <String, Teacher>{};

  /// The teacher with uid [id], if any.
  Teacher? operator [](String id) => _teachers[id];

  /// Adds or replaces [teacher], as signing up would.
  void putTeacher(Teacher teacher) {
    _teachers[teacher.id] = teacher;
    notifyChanged();
  }

  /// Removes the teacher with uid [id], as deleting their profile would.
  void removeTeacher(String id) {
    _teachers.remove(id);
    notifyChanged();
  }

  @override
  Stream<List<Teacher>> watchTeachers() =>
      live(() => _sorted(_teachers.values));

  void _setClassTeacher(SchoolClass schoolClass, String? teacherId) =>
      classes.putClass(
        SchoolClass(
          id: schoolClass.id,
          name: schoolClass.name,
          teacherId: teacherId,
        ),
      );

  void _changeClasses(String? uid, List<String> Function(List<String>) edit) {
    final teacher = uid == null ? null : _teachers[uid];
    if (teacher != null) {
      _teachers[teacher.id] = teacher.withClassIds(edit(teacher.classIds));
    }
  }

  @override
  Future<void> assignClassTeacher({
    required String classId,
    required String teacherId,
  }) async {
    final schoolClass =
        classes[classId] ?? (throw AssignmentException.classGone);
    if (_teachers[teacherId] == null) throw AssignmentException.teacherGone;
    final previousId = schoolClass.teacherId;

    _setClassTeacher(schoolClass, teacherId);
    _changeClasses(teacherId, (ids) => {...ids, classId}.toList());
    if (previousId != teacherId) {
      _changeClasses(previousId, (ids) => [...ids]..remove(classId));
    }
    notifyChanged();
  }

  @override
  Future<void> removeClassTeacher(String classId) async {
    final schoolClass =
        classes[classId] ?? (throw AssignmentException.classGone);
    final previousId = schoolClass.teacherId;
    if (previousId == null) return;

    _setClassTeacher(schoolClass, null);
    _changeClasses(previousId, (ids) => [...ids]..remove(classId));
    notifyChanged();
  }
}
