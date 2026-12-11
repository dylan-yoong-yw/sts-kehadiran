import '../models/monthly_summary.dart';

/// Stores AI summaries, each user's daily request count and summary
/// ratings (FR-AI-01, NFR-AI-03). Kept apart from the AI logic so the
/// limit and saving can be tested on their own.
///
/// The Firestore version (collections aiSummaries, aiUsage and aiFeedback
/// in docs/data-model.md) comes with the Gemini connection.
abstract class SummaryRepository {
  /// The saved summary of [classId] for [month] in [language], if any.
  Future<MonthlySummary?> find(
    String classId,
    DateTime month,
    SummaryLanguage language,
  );

  /// Saves [summary], replacing any for the same class, month and language.
  Future<void> save(MonthlySummary summary);

  /// How many AI requests [uid] has made on the day of [day].
  Future<int> requestsOn(String uid, DateTime day);

  /// Counts one more AI request by [uid] on the day of [day].
  Future<void> addRequest(String uid, DateTime day);

  /// Saves [uid]'s [rating] of the summary [summaryId], replacing theirs.
  Future<void> rate(String summaryId, String uid, SummaryRating rating);
}

/// [SummaryRepository] held in memory while the app runs, for the in-app
/// sample and tests.
class InMemorySummaryRepository implements SummaryRepository {
  final _summaries = <String, MonthlySummary>{};
  final _requests = <String, int>{};

  /// Ratings by `{summaryId}_{uid}`.
  final ratings = <String, SummaryRating>{};

  static String _dayKey(String uid, DateTime day) =>
      '${uid}_${day.year}-${day.month}-${day.day}';

  @override
  Future<MonthlySummary?> find(
    String classId,
    DateTime month,
    SummaryLanguage language,
  ) async => _summaries[MonthlySummary.idFor(classId, month, language)];

  @override
  Future<void> save(MonthlySummary summary) async =>
      _summaries[summary.id] = summary;

  @override
  Future<int> requestsOn(String uid, DateTime day) async =>
      _requests[_dayKey(uid, day)] ?? 0;

  @override
  Future<void> addRequest(String uid, DateTime day) async {
    final key = _dayKey(uid, day);
    _requests[key] = (_requests[key] ?? 0) + 1;
  }

  @override
  Future<void> rate(String summaryId, String uid, SummaryRating rating) async =>
      ratings['${summaryId}_$uid'] = rating;
}
