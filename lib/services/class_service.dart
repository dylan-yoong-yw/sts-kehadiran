import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/school_class.dart';
import '../models/student.dart';
import 'live_store.dart';

/// A student and the name of the class they are in now; null when that
/// class cannot be found.
typedef PlacedStudent = ({Student student, String? className});

/// Reads classes and their students (`classes`, `students`; see
/// docs/data-model.md). Screens depend on this interface so tests and the
/// in-app sample can stand in for Firestore.
abstract class ClassService {
  /// Every class, by name; emits again whenever one changes.
  Stream<List<SchoolClass>> watchClasses();

  /// The students in class [classId], active and archived, by name; emits
  /// again whenever one changes.
  Stream<List<Student>> watchStudents(String classId);

  /// The students with [ids], active or archived, and their classes; an ID
  /// with no student, or one that cannot be read, is left out. Looks among
  /// every class's students, so it is for admins, e.g. to name a student in
  /// a register who has since been transferred to another class (FR-09).
  Future<List<PlacedStudent>> findStudents(Set<String> ids);

  /// How many active students each class has, by class ID (classes with
  /// none are left out); emits again whenever a student changes. Reads
  /// every student, so it is for admins (Manage Classes, FR-02).
  Stream<Map<String, int>> watchActiveStudentCounts();
}

/// Compares names A-Z, ignoring case.
int compareNames(String a, String b) =>
    a.toLowerCase().compareTo(b.toLowerCase());

/// [classes] sorted by name.
List<SchoolClass> sortClasses(Iterable<SchoolClass> classes) =>
    classes.toList()..sort((a, b) => compareNames(a.name, b.name));

/// [students] sorted by name.
List<Student> sortStudents(Iterable<Student> students) =>
    students.toList()..sort((a, b) => compareNames(a.name, b.name));

/// How many of [students] are active in each class, by class ID.
Map<String, int> countActiveStudents(Iterable<Student> students) {
  final counts = <String, int>{};
  for (final s in students) {
    if (s.status == StudentStatus.active) {
      counts.update(s.classId, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  return counts;
}

class FirestoreClassService implements ClassService {
  FirestoreClassService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  @override
  Stream<List<SchoolClass>> watchClasses() => _db
      .collection('classes')
      .snapshots()
      .map(
        (query) => sortClasses(
          query.docs.map((doc) => SchoolClass.fromMap(doc.id, doc.data())),
        ),
      );

  @override
  Stream<List<Student>> watchStudents(String classId) => _db
      .collection('students')
      .where('classId', isEqualTo: classId)
      .snapshots()
      .map((query) => sortStudents(_students(query)));

  @override
  Future<List<PlacedStudent>> findStudents(Set<String> ids) async {
    final students = [
      for (final MapEntry(:key, :value) in (await _get(
        'students',
        ids,
      )).entries)
        ?_student(key, value),
    ];
    final classes = await _get('classes', {
      for (final s in students) s.classId,
    });
    return [
      for (final s in students)
        (
          student: s,
          className: switch (classes[s.classId]) {
            null => null,
            final data => SchoolClass.fromMap(s.classId, data).name,
          },
        ),
    ];
  }

  /// The documents of [collection] with [ids], by ID, without those that do
  /// not exist.
  Future<Map<String, Map<String, dynamic>>> _get(
    String collection,
    Set<String> ids,
  ) async {
    final docs = await Future.wait([
      for (final id in ids) _db.collection(collection).doc(id).get(),
    ]);
    return {for (final doc in docs) doc.id: ?doc.data()};
  }

  // One listener on every student rather than one per class: the same
  // reads, and the counts arrive together.
  @override
  Stream<Map<String, int>> watchActiveStudentCounts() => _db
      .collection('students')
      .snapshots()
      .map((query) => countActiveStudents(_students(query)));

  /// The students in [query], skipping documents that cannot be read.
  static List<Student> _students(QuerySnapshot<Map<String, dynamic>> query) => [
    for (final doc in query.docs) ?_student(doc.id, doc.data()),
  ];

  /// The student at `students/{id}`; null when the document cannot be read.
  static Student? _student(String id, Map<String, dynamic> data) {
    try {
      return Student.fromMap(id, data);
    } on FormatException catch (error) {
      // Shown as "Unknown student" in a register instead.
      debugPrint('Skipping student: ${error.message}');
      return null;
    }
  }
}

/// [ClassService] over classes and students held in memory, for the in-app
/// sample ([MockClassService]) and tests.
class InMemoryClassService with LiveStore implements ClassService {
  InMemoryClassService({
    Iterable<SchoolClass> classes = const [],
    Iterable<Student> students = const [],
  }) {
    for (final c in classes) {
      _classes[c.id] = c;
    }
    for (final s in students) {
      _students[s.id] = s;
    }
  }

  final _classes = <String, SchoolClass>{};
  final _students = <String, Student>{};

  /// The class with [id], if any.
  SchoolClass? operator [](String id) => _classes[id];

  /// Every class held, in no particular order.
  Iterable<SchoolClass> get classes => _classes.values;

  /// The student with [id], if any.
  Student? student(String id) => _students[id];

  /// Every student held, in no particular order.
  Iterable<Student> get students => _students.values;

  /// Adds or replaces [schoolClass].
  void putClass(SchoolClass schoolClass) {
    _classes[schoolClass.id] = schoolClass;
    notifyChanged();
  }

  /// Adds or replaces [student].
  void putStudent(Student student) {
    _students[student.id] = student;
    notifyChanged();
  }

  /// Deletes the class with [id], if any.
  void removeClass(String id) {
    _classes.remove(id);
    notifyChanged();
  }

  /// Deletes the student with [id], if any.
  void removeStudent(String id) {
    _students.remove(id);
    notifyChanged();
  }

  @override
  Stream<List<SchoolClass>> watchClasses() =>
      live(() => sortClasses(_classes.values));

  @override
  Stream<List<Student>> watchStudents(String classId) => live(
    () => sortStudents(_students.values.where((s) => s.classId == classId)),
  );

  @override
  Future<List<PlacedStudent>> findStudents(Set<String> ids) async => [
    for (final id in ids)
      if (_students[id] case final student?)
        (student: student, className: _classes[student.classId]?.name),
  ];

  @override
  Stream<Map<String, int>> watchActiveStudentCounts() =>
      live(() => countActiveStudents(_students.values));
}
