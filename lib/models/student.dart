import 'map_fields.dart';

/// Whether a student is still enrolled.
enum StudentStatus {
  active('active'),

  /// Kept so old registers still show the student's name.
  archived('archived'),

  /// Graduated from Form 5 in a year-end promotion. Hidden like an archived
  /// student, but locked: only undoing the promotion makes them active again.
  pastStudent('past_student');

  const StudentStatus(this.stored);

  /// The value in `students/{id}.status`; not always the same as [name].
  final String stored;

  /// Reads a stored value. Anything unknown counts as active, so a typo
  /// never hides a student from a register.
  static StudentStatus parse(Object? value) {
    final key = value is String ? value.trim().toLowerCase() : null;
    return values.firstWhere((s) => s.stored == key, orElse: () => active);
  }
}

/// A student, stored at `students/{id}`. See docs/data-model.md.
class Student {
  const Student({
    required this.id,
    required this.name,
    required this.classId,
    this.guardianName = '',
    this.guardianPhone = '',
    this.status = StudentStatus.active,
    this.updatedAt,
    this.updatedBy,
  });

  final String id;
  final String name;
  final String classId;

  /// Parent or guardian to contact about absences (FR-02); may be blank.
  final String guardianName;
  final String guardianPhone;

  final StudentStatus status;

  /// When a teacher or admin last added or changed the student in the app;
  /// null for students entered in the console, and for a moment after a
  /// change until the server has set its time.
  final DateTime? updatedAt;

  /// uid of that teacher or admin; null for students entered in the
  /// console.
  final String? updatedBy;

  /// Reads `students/{id}`.
  ///
  /// Throws a [FormatException] when the name or class is missing, since
  /// such a student cannot be shown or placed; services skip those
  /// documents.
  factory Student.fromMap(String id, Map<String, dynamic> data) {
    final name = data.text('name');
    final classId = data.text('classId');
    if (name == null || classId == null) {
      throw FormatException('students/$id needs a name and a classId');
    }
    return Student(
      id: id,
      name: name,
      classId: classId,
      guardianName: data.text('guardianName') ?? '',
      guardianPhone: data.text('guardianPhone') ?? '',
      status: StudentStatus.parse(data['status']),
      updatedAt: data.time('updatedAt'),
      updatedBy: data.text('updatedBy'),
    );
  }

  /// The document's fields. [updatedAt] is a [DateTime], which Firestore
  /// stores as a timestamp; the app itself writes the server's time.
  Map<String, Object?> toMap() => {
    'name': name,
    'classId': classId,
    'guardianName': guardianName,
    'guardianPhone': guardianPhone,
    'status': status.stored,
    'updatedAt': updatedAt,
    'updatedBy': updatedBy,
  };

  @override
  bool operator ==(Object other) =>
      other is Student &&
      other.id == id &&
      other.name == name &&
      other.classId == classId &&
      other.guardianName == guardianName &&
      other.guardianPhone == guardianPhone &&
      other.status == status &&
      other.updatedAt == updatedAt &&
      other.updatedBy == updatedBy;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    classId,
    guardianName,
    guardianPhone,
    status,
    updatedAt,
    updatedBy,
  );

  @override
  String toString() => 'Student($id, $name, $classId, ${status.name})';
}
