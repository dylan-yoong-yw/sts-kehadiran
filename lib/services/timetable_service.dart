import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/lesson.dart';
import 'live_store.dart';

/// Reads and changes a teacher's weekly timetable
/// (`users/{uid}/timetable`; see docs/data-model.md). Screens depend on this
/// interface so tests and the in-app sample can stand in for Firestore.
abstract class TimetableService {
  /// Every lesson of [teacherId]'s week, by start time; emits again
  /// whenever one changes.
  Stream<List<Lesson>> watchLessons(String teacherId);

  /// Saves a new lesson; its [Lesson.id] is ignored.
  Future<void> addLesson(String teacherId, Lesson lesson);

  /// Replaces the lesson with [Lesson.id].
  Future<void> updateLesson(String teacherId, Lesson lesson);

  Future<void> deleteLesson(String teacherId, String lessonId);
}

class FirestoreTimetableService implements TimetableService {
  FirestoreTimetableService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _timetable(String teacherId) =>
      _db.collection('users').doc(teacherId).collection('timetable');

  Map<String, Object?> _write(Lesson lesson) => {
    ...lesson.toMap(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  @override
  Stream<List<Lesson>> watchLessons(String teacherId) =>
      _timetable(teacherId).snapshots().map((query) {
        final lessons = <Lesson>[];
        for (final doc in query.docs) {
          try {
            lessons.add(Lesson.fromMap(doc.id, doc.data()));
          } on FormatException catch (error) {
            // A lesson typed wrongly in the console is left out.
            debugPrint('Skipping lesson: ${error.message}');
          }
        }
        return sortByStart(lessons);
      });

  @override
  Future<void> addLesson(String teacherId, Lesson lesson) =>
      _timetable(teacherId).add(_write(lesson));

  @override
  Future<void> updateLesson(String teacherId, Lesson lesson) {
    if (lesson.id.isEmpty) {
      throw ArgumentError.value(lesson, 'lesson', 'has no id');
    }
    return _timetable(teacherId).doc(lesson.id).set(_write(lesson));
  }

  @override
  Future<void> deleteLesson(String teacherId, String lessonId) =>
      _timetable(teacherId).doc(lessonId).delete();
}

/// [TimetableService] over lessons held in memory, for the in-app sample
/// (`MockTimetableService`) and tests. A teacher with no lessons of their
/// own yet starts with a copy of [sampleWeek].
class InMemoryTimetableService with LiveStore implements TimetableService {
  InMemoryTimetableService({this.sampleWeek = const []});

  final List<Lesson> sampleWeek;
  final _byTeacher = <String, Map<String, Lesson>>{};
  var _nextId = 1;

  String _newId() => 'lesson-${_nextId++}';

  Map<String, Lesson> _lessonsOf(String teacherId) =>
      _byTeacher.putIfAbsent(teacherId, () {
        final lessons = <String, Lesson>{};
        for (final lesson in sampleWeek) {
          final id = lesson.id.isEmpty ? _newId() : lesson.id;
          lessons[id] = lesson.copyWith(id: id);
        }
        return lessons;
      });

  /// [teacherId]'s lessons now, by start time.
  List<Lesson> lessonsOf(String teacherId) =>
      sortByStart(_lessonsOf(teacherId).values);

  @override
  Stream<List<Lesson>> watchLessons(String teacherId) =>
      live(() => lessonsOf(teacherId));

  @override
  Future<void> addLesson(String teacherId, Lesson lesson) async {
    final id = _newId();
    _lessonsOf(teacherId)[id] = lesson.copyWith(id: id);
    notifyChanged();
  }

  @override
  Future<void> updateLesson(String teacherId, Lesson lesson) async {
    final lessons = _lessonsOf(teacherId);
    if (!lessons.containsKey(lesson.id)) {
      throw StateError('No lesson ${lesson.id}.');
    }
    lessons[lesson.id] = lesson;
    notifyChanged();
  }

  @override
  Future<void> deleteLesson(String teacherId, String lessonId) async {
    _lessonsOf(teacherId).remove(lessonId);
    notifyChanged();
  }
}
