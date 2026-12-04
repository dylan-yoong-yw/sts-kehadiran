import 'map_fields.dart';

/// A class, e.g. "5 Bijak", stored at `classes/{id}`. See
/// docs/data-model.md.
class SchoolClass {
  const SchoolClass({required this.id, required this.name, this.teacherId});

  final String id;
  final String name;

  /// The class teacher's uid; null while no teacher is assigned.
  final String? teacherId;

  /// Whether a teacher has been assigned, so a register is expected daily.
  bool get isAssigned => teacherId != null;

  /// Reads `classes/{id}`. A missing name falls back to the [id], and a
  /// blank `teacherId` counts as unassigned.
  factory SchoolClass.fromMap(String id, Map<String, dynamic> data) =>
      SchoolClass(
        id: id,
        name: data.text('name') ?? id,
        teacherId: data.text('teacherId'),
      );

  Map<String, Object?> toMap() => {'name': name, 'teacherId': teacherId};

  @override
  bool operator ==(Object other) =>
      other is SchoolClass &&
      other.id == id &&
      other.name == name &&
      other.teacherId == teacherId;

  @override
  int get hashCode => Object.hash(id, name, teacherId);

  @override
  String toString() => 'SchoolClass($id, $name, teacher: $teacherId)';
}
