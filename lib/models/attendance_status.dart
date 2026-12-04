/// A student's mark in an attendance register (FR-03), stored as the
/// lower-case [name] in `attendance/{id}.entries`.
enum AttendanceStatus {
  present('Present'),
  absent('Absent'),
  late('Late');

  const AttendanceStatus(this.label);

  /// Shown to users, e.g. "Absent".
  final String label;

  /// Reads a stored value; null when it is not a known status. Case and
  /// surrounding spaces are ignored.
  static AttendanceStatus? parse(Object? value) {
    if (value is! String) return null;
    final key = value.trim().toLowerCase();
    for (final status in values) {
      if (status.name == key) return status;
    }
    return null;
  }
}
