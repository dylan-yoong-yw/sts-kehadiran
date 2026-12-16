import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/monthly_summary.dart';

/// Stores AI summaries, each user's daily request count and summary
/// ratings (FR-AI-01, NFR-AI-03). Kept apart from the AI logic so the
/// limit and saving can be tested on their own.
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

/// [SummaryRepository] over Firestore: `aiSummaries`, `aiUsage` and
/// `aiFeedback` (docs/data-model.md; rules in firestore.rules).
///
/// Writes are not awaited: Firestore saves them on the phone at once and
/// sends them when online, but their futures only complete once the server
/// has them, which would hold the screen while offline.
class FirestoreSummaryRepository implements SummaryRepository {
  FirestoreSummaryRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _usage(String uid, DateTime day) =>
      _db.collection('aiUsage').doc('${uid}_${dayKey(day)}');

  /// e.g. "2026-10-21", the school's calendar day (docs/data-model.md).
  static String dayKey(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  @override
  Future<MonthlySummary?> find(
    String classId,
    DateTime month,
    SummaryLanguage language,
  ) async {
    try {
      final doc = await _db
          .collection('aiSummaries')
          .doc(MonthlySummary.idFor(classId, month, language))
          .get();
      final data = doc.data();
      return data == null ? null : MonthlySummary.fromMap(data);
    } on FirebaseException catch (error) {
      // Offline with nothing cached, or not allowed: no saved summary.
      debugPrint('Could not read the saved AI summary: ${error.code}');
      return null;
    } on FormatException catch (error) {
      debugPrint('Skipping a saved AI summary: ${error.message}');
      return null;
    }
  }

  @override
  Future<void> save(MonthlySummary summary) async => _send(
    _db.collection('aiSummaries').doc(summary.id).set({
      ...summary.toMap(),
      'generatedAt': FieldValue.serverTimestamp(),
    }),
    'save the AI summary',
  );

  @override
  Future<int> requestsOn(String uid, DateTime day) async {
    try {
      final count = (await _usage(uid, day).get()).data()?['requestCount'];
      return count is int ? count : 0;
    } on FirebaseException catch (error) {
      // Offline with nothing cached: the AI cannot be reached either, so
      // the request will fall back without using the quota.
      debugPrint('Could not read today\'s AI requests: ${error.code}');
      return 0;
    }
  }

  @override
  Future<void> addRequest(String uid, DateTime day) async {
    final usage = _usage(uid, day);
    final DocumentSnapshot<Map<String, dynamic>> current;
    try {
      current = await usage.get();
    } on FirebaseException catch (error) {
      debugPrint('Could not count the AI request: ${error.code}');
      return;
    }
    // The rules allow creating at 1 and adding 1 at a time, up to 5
    // (NFR-AI-03), so the count cannot be reset or skipped.
    _send(
      current.exists
          ? usage.update({'requestCount': FieldValue.increment(1)})
          : usage.set({'uid': uid, 'date': dayKey(day), 'requestCount': 1}),
      'count the AI request',
    );
  }

  @override
  Future<void> rate(String summaryId, String uid, SummaryRating rating) async =>
      _send(
        _db.collection('aiFeedback').doc('${summaryId}_$uid').set({
          'summaryId': summaryId,
          'uid': uid,
          'rating': rating.name,
          'createdAt': FieldValue.serverTimestamp(),
        }),
        'save the rating',
      );

  /// Lets [write] finish in the background, logging a refusal.
  static void _send(Future<void> write, String what) => unawaited(
    write.catchError((Object error) {
      debugPrint('Could not $what: $error');
    }),
  );
}
