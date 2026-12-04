import 'package:flutter/foundation.dart' show listEquals;

import 'map_fields.dart';

/// A user with role "teacher", as the admin sees them when assigning class
/// teachers. Read from `users/{uid}`; see docs/data-model.md.
class Teacher {
  const Teacher({
    required this.id,
    required this.name,
    this.title,
    this.classIds = const [],
  });

  /// The teacher's uid.
  final String id;
  final String name;

  /// e.g. "Ms."; null when not given.
  final String? title;

  /// The classes this teacher is class teacher of, as stored on their
  /// profile. Mirrors `classes.teacherId`.
  final List<String> classIds;

  /// How the teacher is addressed, e.g. "Ms. Tan".
  String get displayName => title == null ? name : '$title $name';

  /// Whether [query] appears in the teacher's name, ignoring case and
  /// surrounding spaces. An empty query matches everyone.
  bool matches(String query) =>
      displayName.toLowerCase().contains(query.trim().toLowerCase());

  /// Reads `users/{id}`. A missing name falls back to the email, so the
  /// teacher can still be told apart; blank or non-text class IDs are
  /// skipped.
  factory Teacher.fromMap(String id, Map<String, dynamic> data) => Teacher(
    id: id,
    name: data.text('name') ?? data.text('email') ?? 'Unnamed teacher',
    title: data.text('title'),
    classIds: switch (data['classIds']) {
      final List<dynamic> ids => List.unmodifiable([
        for (final id in ids)
          if (id is String && id.trim().isNotEmpty) id.trim(),
      ]),
      _ => const [],
    },
  );

  /// This teacher with [classIds] instead.
  Teacher withClassIds(List<String> classIds) => Teacher(
    id: id,
    name: name,
    title: title,
    classIds: List.unmodifiable(classIds),
  );

  @override
  bool operator ==(Object other) =>
      other is Teacher &&
      other.id == id &&
      other.name == name &&
      other.title == title &&
      listEquals(other.classIds, classIds);

  @override
  int get hashCode => Object.hash(id, name, title, Object.hashAll(classIds));

  @override
  String toString() => 'Teacher($id, $displayName, $classIds)';
}
