import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/school_class.dart';
import '../models/student.dart';
import 'live_store.dart';

/// Reads classes and their students (`classes`, `students`; see
/// docs/data-model.md). Screens depend on this interface so tests and the
/// in-app sample can stand in for Firestore.
abstract class ClassService {
  /// Every class, by name; emits again whenever one changes.
  Stream<List<SchoolClass>> watchClasses();

  /// The students in class [classId], active and archived, by name; emits
  /// again whenever one changes.
  Stream<List<Student>> watchStudents(String classId);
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
      .map((query) {
        final students = <Student>[];
        for (final doc in query.docs) {
          try {
            students.add(Student.fromMap(doc.id, doc.data()));
          } on FormatException catch (error) {
            // Shown as "Unknown student" in a register instead.
            debugPrint('Skipping student: ${error.message}');
          }
        }
        return sortStudents(students);
      });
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

  @override
  Stream<List<SchoolClass>> watchClasses() =>
      live(() => sortClasses(_classes.values));

  @override
  Stream<List<Student>> watchStudents(String classId) => live(
    () => sortStudents(_students.values.where((s) => s.classId == classId)),
  );
}
