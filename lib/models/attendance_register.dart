import 'package:flutter/foundation.dart' show mapEquals;

import 'attendance_status.dart';
import 'map_fields.dart';

/// Whether the admin has keyed a register into the school system (FR-08).
enum RegisterStatus {
  /// Sent by the teacher; waiting for the admin.
  submitted,

  /// Keyed into the school system by the admin.
  processed;

  /// Reads a stored value. Anything other than "processed" counts as
  /// submitted, so an unreadable register is still offered for processing.
  static RegisterStatus parse(Object? value) =>
      value is String && value.trim().toLowerCase() == 'processed'
      ? processed
      : submitted;
}

/// One class's attendance for one day, stored at
/// `attendance/{classId}_{yyyy-MM-dd}`. See docs/data-model.md.
class AttendanceRegister {
  AttendanceRegister({
    required this.classId,
    required this.className,
    required DateTime date,
    this.teacherId,
    this.entries = const {},
    this.status = RegisterStatus.submitted,
    this.submittedAt,
    this.processedAt,
    this.processedBy,
  }) : date = DateTime(date.year, date.month, date.day);

  final String classId;

  /// Copy of the class's name when the register was submitted.
  final String className;

  /// The school day, at local midnight.
  final DateTime date;

  /// uid of the teacher who submitted the register.
  final String? teacherId;

  /// Each student's mark, by student ID.
  final Map<String, AttendanceStatus> entries;

  final RegisterStatus status;

  /// When the teacher submitted; null only for malformed documents.
  final DateTime? submittedAt;

  /// When the admin pressed "Done"; null while [status] is submitted, and
  /// also for a moment after "Done" until the server has set its time.
  final DateTime? processedAt;

  /// uid of the admin who pressed "Done"; null while submitted.
  final String? processedBy;

  /// The document ID: `{classId}_{yyyy-MM-dd}`.
  String get id => idFor(classId, date);

  bool get isProcessed => status == RegisterStatus.processed;

  /// How many students have [mark].
  int count(AttendanceStatus mark) =>
      entries.values.where((value) => value == mark).length;

  /// The register's document ID: one register per class per day.
  static String idFor(String classId, DateTime date) =>
      '${classId}_${dateKey(date)}';

  /// [date] as `yyyy-MM-dd`, e.g. "2026-10-21".
  static String dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Reads a `yyyy-MM-dd` date; null when it is not one.
  static DateTime? parseDateKey(Object? value) {
    if (value is! String) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
    if (match == null) return null;
    final [year, month, day] = [
      for (var i = 1; i <= 3; i++) int.parse(match[i]!),
    ];
    final date = DateTime(year, month, day);
    // Rejects dates that roll over, e.g. 2026-02-30.
    return date.month == month && date.day == day ? date : null;
  }

  /// Reads `attendance/{id}`.
  ///
  /// The class and date can always be recovered from the [id], so a
  /// register is never dropped for a missing field. Marks that are not a
  /// known [AttendanceStatus] are skipped. Throws a [FormatException] only
  /// when neither the fields nor the [id] give a class and a date.
  factory AttendanceRegister.fromMap(String id, Map<String, dynamic> data) {
    final split = id.lastIndexOf('_');
    final idClass = split > 0 ? id.substring(0, split) : null;
    final idDate = split > 0 ? parseDateKey(id.substring(split + 1)) : null;

    final classId = data.text('classId') ?? idClass;
    final date = parseDateKey(data['date']) ?? idDate;
    if (classId == null || date == null) {
      throw FormatException('attendance/$id has no class or date');
    }
    final entries = <String, AttendanceStatus>{};
    if (data['entries'] case final Map<dynamic, dynamic> raw) {
      for (final MapEntry(:key, :value) in raw.entries) {
        final mark = AttendanceStatus.parse(value);
        if (key is String && mark != null) entries[key] = mark;
      }
    }
    return AttendanceRegister(
      classId: classId,
      className: data.text('className') ?? classId,
      date: date,
      teacherId: data.text('teacherId'),
      entries: Map.unmodifiable(entries),
      status: RegisterStatus.parse(data['status']),
      submittedAt: data.time('submittedAt'),
      processedAt: data.time('processedAt'),
      processedBy: data.text('processedBy'),
    );
  }

  /// The document's fields. Times are [DateTime]s, which Firestore stores
  /// as timestamps; the app itself writes server timestamps instead.
  Map<String, Object?> toMap() => {
    'classId': classId,
    'className': className,
    'date': dateKey(date),
    'teacherId': teacherId,
    'entries': {for (final e in entries.entries) e.key: e.value.name},
    'status': status.name,
    'submittedAt': submittedAt,
    'processedAt': processedAt,
    'processedBy': processedBy,
  };

  /// This register after an admin pressed "Done".
  AttendanceRegister markedProcessed({
    required String by,
    required DateTime? at,
  }) => _copyWith(status: RegisterStatus.processed, at: at, by: by);

  /// This register after an admin pressed "Undo".
  AttendanceRegister markedUnprocessed() =>
      _copyWith(status: RegisterStatus.submitted, at: null, by: null);

  AttendanceRegister _copyWith({
    required RegisterStatus status,
    required DateTime? at,
    required String? by,
  }) => AttendanceRegister(
    classId: classId,
    className: className,
    date: date,
    teacherId: teacherId,
    entries: entries,
    status: status,
    submittedAt: submittedAt,
    processedAt: at,
    processedBy: by,
  );

  @override
  bool operator ==(Object other) =>
      other is AttendanceRegister &&
      other.classId == classId &&
      other.className == className &&
      other.date == date &&
      other.teacherId == teacherId &&
      mapEquals(other.entries, entries) &&
      other.status == status &&
      other.submittedAt == submittedAt &&
      other.processedAt == processedAt &&
      other.processedBy == processedBy;

  @override
  int get hashCode => Object.hash(
    classId,
    className,
    date,
    teacherId,
    Object.hashAllUnordered(
      entries.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    status,
    submittedAt,
    processedAt,
    processedBy,
  );

  @override
  String toString() => 'AttendanceRegister($id, ${status.name})';
}
