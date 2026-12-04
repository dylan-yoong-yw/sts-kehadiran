import 'attendance_register.dart';
import 'school_class.dart';

/// What the admin sees for one day (FR-05): the registers submitted, and
/// the classes still expected to submit one.
class DaySubmissions {
  DaySubmissions._(this.registers, this.notSubmitted, this.expectedCount);

  /// Sorts [registers] for the admin and finds the assigned [classes] with
  /// no register among them.
  factory DaySubmissions.from(
    Iterable<AttendanceRegister> registers,
    Iterable<SchoolClass> classes,
  ) {
    final sorted = registers.toList()
      ..sort((a, b) {
        // Work still to do comes first.
        if (a.isProcessed != b.isProcessed) return a.isProcessed ? 1 : -1;
        return _byName(a.className, b.className);
      });
    final submittedIds = {for (final register in sorted) register.classId};
    final assigned = classes.where((c) => c.isAssigned).toList();
    final missing = assigned.where((c) => !submittedIds.contains(c.id)).toList()
      ..sort((a, b) => _byName(a.name, b.name));
    return DaySubmissions._(
      List.unmodifiable(sorted),
      List.unmodifiable(missing),
      assigned.length,
    );
  }

  /// Unprocessed registers first, then processed; each by class name.
  final List<AttendanceRegister> registers;

  /// Classes with a teacher but no register for the day, by name.
  final List<SchoolClass> notSubmitted;

  /// How many classes have a teacher, so are expected to submit.
  final int expectedCount;

  /// How many of the [expectedCount] classes have submitted. Registers from
  /// classes with no teacher are listed but not counted here.
  int get submittedCount => expectedCount - notSubmitted.length;

  /// How many registers still need keying into the school system.
  int get awaitingProcessing => registers.where((r) => !r.isProcessed).length;

  static int _byName(String a, String b) {
    final order = a.toLowerCase().compareTo(b.toLowerCase());
    return order != 0 ? order : a.compareTo(b);
  }
}
