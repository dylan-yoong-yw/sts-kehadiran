import '../core/validators.dart';

/// Why a teacher's change was refused, in words that can be shown to the
/// teacher as they are. Teacher screens can catch this one type and show
/// [message]; the subtypes say more for screens that need it. The admin's
/// class and student changes (`SchoolAdminService`) use the same types.
abstract class TeacherDataException implements Exception {
  const TeacherDataException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The signed-in teacher is not the class teacher of the class (or it no
/// longer exists). Firestore rules refuse the same.
class NotYourClassException extends TeacherDataException {
  const NotYourClassException(this.classId)
    : super(
        'You are not the class teacher of this class. '
        'Ask the admin if this is wrong.',
      );

  final String classId;
}

/// The register has been keyed into the school system ("processed") by the
/// office, so it can no longer be changed (FR-03, FR-08).
class RegisterLockedException extends TeacherDataException {
  const RegisterLockedException(this.registerId)
    : super('Already processed by the office; ask the admin to undo.');

  final String registerId;
}

/// The register cannot be submitted as it is (FR-03).
class RegisterValidationException extends TeacherDataException {
  const RegisterValidationException(
    super.message, {
    this.missingStudentIds = const {},
    this.unknownStudentIds = const {},
  });

  /// Active students of the class with no mark.
  final Set<String> missingStudentIds;

  /// Marked students who are not in the class.
  final Set<String> unknownStudentIds;

  static const futureDate = RegisterValidationException(
    'Attendance cannot be taken for a future date.',
  );
}

/// The data needed to check a change is neither on the server (no
/// internet) nor saved on this phone yet.
class NotAvailableOfflineException extends TeacherDataException {
  const NotAvailableOfflineException()
    : super(
        'This class has not been loaded on this phone yet. '
        'Connect to the internet and try again.',
      );
}

/// A student's details are not valid (FR-02). [fieldErrors] gives a message
/// for each field that is wrong, keyed `name`, `guardianName` or
/// `guardianPhone`, to show under that field.
class StudentValidationException extends TeacherDataException {
  StudentValidationException(this.fieldErrors)
    : super(fieldErrors.values.first);

  final Map<String, String> fieldErrors;
}

/// The student no longer exists (e.g. removed in the console).
class StudentNotFoundException extends TeacherDataException {
  const StudentNotFoundException(this.studentId)
    : super('This student could not be found. Reload the list.');

  final String studentId;
}

/// The student graduated in a year-end promotion, so they can no longer be
/// edited, archived or restored. Firestore rules refuse the same.
class StudentGraduatedException extends TeacherDataException {
  const StudentGraduatedException(this.studentId)
    : super(
        'This student has graduated, so their record can no longer be '
        'changed.',
      );

  final String studentId;
}

/// What is wrong with a class name (Manage Classes, FR-02). The length
/// messages are those of [validateClassName].
enum ClassNameProblem {
  empty('Please enter the class name.'),
  tooShort('Class name must be at least $minClassNameLength characters.'),
  tooLong('Class name must be $maxClassNameLength characters or fewer.'),
  duplicate('A class with this name already exists.');

  const ClassNameProblem(this.message);

  /// Shown under the name field.
  final String message;
}

/// A class name is not valid or is already taken (admin's Manage Classes,
/// FR-02). [problem] says which; [message] is shown under the name field.
class ClassValidationException extends TeacherDataException {
  ClassValidationException(this.problem) : super(problem.message);

  final ClassNameProblem problem;
}

/// The student is marked in an attendance register, of their class now or
/// of one they were in before, so they cannot be deleted (FR-02).
class StudentHasAttendanceException extends TeacherDataException {
  const StudentHasAttendanceException(this.studentId)
    : super(
        'This student has attendance records, so they can’t be deleted. '
        'Archive students who leave, so old registers keep their names.',
      );

  final String studentId;
}

/// What keeps a class from being deleted (FR-02).
enum ClassInUse {
  registers('This class has attendance records, so it can’t be deleted.'),
  students(
    'This class still has students, so it can’t be deleted. Transfer or '
    'delete them first, including archived students.',
  );

  const ClassInUse(this.message);

  final String message;
}

/// The class has attendance registers or students, so it cannot be deleted
/// (FR-02). [reason] says which; registers come first when it has both,
/// since moving the students would not help.
class ClassInUseException extends TeacherDataException {
  ClassInUseException(this.classId, this.reason) : super(reason.message);

  final String classId;
  final ClassInUse reason;
}

/// Deleting needs the server, to check for attendance records first.
class DeleteNeedsInternetException extends TeacherDataException {
  const DeleteNeedsInternetException()
    : super('Deleting needs the internet. Connect and try again.');
}

/// The class no longer exists (e.g. removed in the console).
class ClassNotFoundException extends TeacherDataException {
  const ClassNotFoundException(this.classId)
    : super('This class could not be found. Reload the list.');

  final String classId;
}
