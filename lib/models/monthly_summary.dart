import 'map_fields.dart';

/// Languages an AI summary can be written in (FR-AI-01, NFR-AI-06).
enum SummaryLanguage {
  en('en', 'English'),
  ms('ms', 'Bahasa Melayu');

  const SummaryLanguage(this.code, this.label);

  /// Stored and sent to the AI, e.g. "ms".
  final String code;

  /// Shown on the language choice.
  final String label;
}

/// A checked AI summary of one class's attendance for one month
/// (FR-AI-01). Saved so it is shown again the next time, and reused instead
/// of asking the AI again while the attendance has not changed.
class MonthlySummary {
  const MonthlySummary({
    required this.classId,
    required this.className,
    required this.month,
    required this.language,
    required this.text,
    required this.statsKey,
    required this.generatedBy,
    required this.generatedAt,
  });

  final String classId;
  final String className;

  /// The first day of the month summarised.
  final DateTime month;

  final SummaryLanguage language;

  /// The summary as shown, with student names put back. Every number in it
  /// was checked against the app's own counts (NFR-AI-05).
  final String text;

  /// Fingerprint of the statistics it was written from; a different key
  /// means the attendance has changed since.
  final String statsKey;

  /// uid of the teacher or admin who asked for it.
  final String generatedBy;
  final DateTime generatedAt;

  /// `{classId}_{yyyy-MM}_{language}`: one saved summary per class, month
  /// and language.
  String get id => idFor(classId, month, language);

  static String idFor(String classId, DateTime month, SummaryLanguage lang) =>
      '${classId}_${monthKey(month)}_${lang.code}';

  /// e.g. "2026-10".
  static String monthKey(DateTime month) =>
      '${month.year}-${month.month.toString().padLeft(2, '0')}';

  /// Reads `aiSummaries/{id}` (docs/data-model.md). Throws a
  /// [FormatException] when a required field is missing or wrong.
  factory MonthlySummary.fromMap(Map<String, dynamic> data) {
    final classId = data.text('classId');
    final month = RegExp(r'^(\d{4})-(\d{2})$')
        .firstMatch(data.text('month') ?? '');
    final language = SummaryLanguage.values
        .where((l) => l.code == data.text('language'))
        .firstOrNull;
    final text = data.text('summaryText');
    if (classId == null || month == null || language == null || text == null) {
      throw const FormatException('Not a complete AI summary.');
    }
    return MonthlySummary(
      classId: classId,
      className: data.text('className') ?? classId,
      month: DateTime(int.parse(month[1]!), int.parse(month[2]!)),
      language: language,
      text: text,
      statsKey: data.text('statsKey') ?? '',
      generatedBy: data.text('generatedBy') ?? '',
      // Null while a just-saved server time is waiting for the server.
      generatedAt: data.time('generatedAt') ?? DateTime.now(),
    );
  }

  /// The fields of `aiSummaries/{id}`, without `generatedAt`, which the
  /// writer sets to the server time.
  Map<String, Object?> toMap() => {
    'classId': classId,
    'className': className,
    'month': monthKey(month),
    'language': language.code,
    'summaryText': text,
    'statsKey': statsKey,
    'generatedBy': generatedBy,
  };
}

/// A teacher's or admin's rating of a summary (FR-AI-01 output: feedback
/// buttons). Holds no student data.
enum SummaryRating { up, down }
