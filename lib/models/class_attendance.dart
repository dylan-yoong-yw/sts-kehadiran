/// Whether today's attendance for a class has been submitted (FR-03).
enum ClassSubmissionStatus {
  notTaken('Not taken'),
  submitted('Submitted');

  const ClassSubmissionStatus(this.label);

  final String label;
}

/// Today's attendance status for one class the teacher is responsible for.
class ClassAttendance {
  const ClassAttendance({required this.className, this.status});

  final String className;

  /// Null while today's register is loading or could not be loaded.
  final ClassSubmissionStatus? status;
}
