import 'package:flutter/foundation.dart' show mapEquals;
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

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
    this.checkInTimes = const {},
    this.status = RegisterStatus.submitted,
    this.submittedAt,
    this.processedAt,
    this.processedBy,
    this.editedAt,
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

  /// Each student's check-in time, by student ID, when recorded.
  final Map<String, DateTime> checkInTimes;

  final RegisterStatus status;

  /// When the teacher submitted; null only for malformed documents.
  final DateTime? submittedAt;

  /// When the admin pressed "Done"; null while [status] is submitted, and
  /// also for a moment after "Done" until the server has set its time.
  final DateTime? processedAt;

  /// uid of the admin who pressed "Done"; null while submitted.
  final String? processedBy;

  /// When the teacher last changed the register after first submitting it
  /// (FR-03), so the admin can see it was edited; null if never edited.
  final DateTime? editedAt;

  bool get isEdited => editedAt != null;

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
    final checkInTimes = <String, DateTime>{};
    if (data['checkInTimes'] case final Map<dynamic, dynamic> raw) {
      for (final MapEntry(:key, :value) in raw.entries) {
        if (key is String) {
          final time = switch (value) {
            DateTime time => time,
            Timestamp timestamp => timestamp.toDate(),
            _ => null,
          };
          if (time != null) checkInTimes[key] = time;
        }
      }
    }
    return AttendanceRegister(
      classId: classId,
      className: data.text('className') ?? classId,
      date: date,
      teacherId: data.text('teacherId'),
      entries: Map.unmodifiable(entries),
      checkInTimes: Map.unmodifiable(checkInTimes),
      status: RegisterStatus.parse(data['status']),
      submittedAt: data.time('submittedAt'),
      processedAt: data.time('processedAt'),
      processedBy: data.text('processedBy'),
      editedAt: data.time('editedAt'),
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
    'checkInTimes': checkInTimes,
    'status': status.name,
    'submittedAt': submittedAt,
    'processedAt': processedAt,
    'processedBy': processedBy,
    'editedAt': editedAt,
  };

  /// This register after an admin pressed "Done".
  AttendanceRegister markedProcessed({
    required String by,
    required DateTime? at,
  }) => _copyWith(status: RegisterStatus.processed, processed: (at, by));

  /// This register after an admin pressed "Undo".
  AttendanceRegister markedUnprocessed() =>
      _copyWith(status: RegisterStatus.submitted, processed: (null, null));

  /// This register after the teacher submitted it again with [entries] at
  /// [at] (FR-03): only the marks, [submittedAt] and [editedAt] change.
  AttendanceRegister resubmitted({
    required Map<String, AttendanceStatus> entries,
    Map<String, DateTime> checkInTimes = const {},
    required DateTime at,
  }) => _copyWith(
    entries: Map.unmodifiable(entries),
    checkInTimes: Map.unmodifiable(checkInTimes),
    submittedAt: at,
    editedAt: at,
  );

  /// A copy with the given fields changed. [processed] is (processedAt,
  /// processedBy), given together because either may become null.
  AttendanceRegister _copyWith({
    RegisterStatus? status,
    Map<String, AttendanceStatus>? entries,
    Map<String, DateTime>? checkInTimes,
    DateTime? submittedAt,
    DateTime? editedAt,
    (DateTime?, String?)? processed,
  }) => AttendanceRegister(
    classId: classId,
    className: className,
    date: date,
    teacherId: teacherId,
    entries: entries ?? this.entries,
    checkInTimes: checkInTimes ?? this.checkInTimes,
    status: status ?? this.status,
    submittedAt: submittedAt ?? this.submittedAt,
    processedAt: processed == null ? processedAt : processed.$1,
    processedBy: processed == null ? processedBy : processed.$2,
    editedAt: editedAt ?? this.editedAt,
  );

  @override
  bool operator ==(Object other) =>
      other is AttendanceRegister &&
      other.classId == classId &&
      other.className == className &&
      other.date == date &&
      other.teacherId == teacherId &&
      mapEquals(other.entries, entries) &&
      mapEquals(other.checkInTimes, checkInTimes) &&
      other.status == status &&
      other.submittedAt == submittedAt &&
      other.processedAt == processedAt &&
      other.processedBy == processedBy &&
      other.editedAt == editedAt;

  @override
  int get hashCode => Object.hash(
    classId,
    className,
    date,
    teacherId,
    Object.hashAllUnordered(
      entries.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    Object.hashAllUnordered(
      checkInTimes.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    status,
    submittedAt,
    processedAt,
    processedBy,
    editedAt,
  );

  @override
  String toString() => 'AttendanceRegister($id, ${status.name})';
}
