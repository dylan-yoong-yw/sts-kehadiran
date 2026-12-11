import 'package:flutter/foundation.dart';

import '../models/monthly_summary.dart';
import '../models/school_class.dart';
import '../services/ai_summary_service.dart';

/// State of the Monthly AI summary screen (FR-AI-01, FR-AI-03): the chosen
/// class, month and language, and the result of the last request.
class AiSummaryController extends ChangeNotifier {
  AiSummaryController({
    required this.service,
    required this.uid,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    final today = _now();
    _month = DateTime(today.year, today.month);
  }

  final AiSummaryService service;

  /// The signed-in teacher or admin.
  final String uid;
  final DateTime Function() _now;

  SchoolClass? _schoolClass;
  SchoolClass? get schoolClass => _schoolClass;

  late DateTime _month;

  /// The first day of the chosen month; the current month to begin with.
  DateTime get month => _month;

  SummaryLanguage _language = SummaryLanguage.en;
  SummaryLanguage get language => _language;

  bool _loading = false;

  /// Whether a summary is being made.
  bool get loading => _loading;

  AiSummaryResult? _result;

  /// The last result for the current choices; null before Generate.
  AiSummaryResult? get result => _result;

  Object? _error;

  /// Set when the attendance itself could not be loaded.
  Object? get error => _error;

  SummaryRating? _rating;

  /// The user's rating of the summary shown, once given.
  SummaryRating? get rating => _rating;

  bool _disposed = false;

  /// Whether the month after [month] has started, so it can be chosen.
  bool get canGoForward {
    final today = _now();
    return DateTime(
      _month.year,
      _month.month + 1,
    ).isBefore(DateTime(today.year, today.month + 1));
  }

  /// Chooses [schoolClass] without notifying listeners, for the class
  /// picked while the screen is being built.
  void initClass(SchoolClass schoolClass) {
    if (schoolClass.id == _schoolClass?.id) return;
    _schoolClass = schoolClass;
    _result = null;
    _error = null;
    _rating = null;
  }

  void selectClass(SchoolClass schoolClass) {
    if (schoolClass.id == _schoolClass?.id) return;
    _schoolClass = schoolClass;
    _clear();
  }

  /// Moves the chosen month by [months] (−1 for the month before).
  void moveMonth(int months) {
    if (months > 0 && !canGoForward) return;
    _month = DateTime(_month.year, _month.month + months);
    _clear();
  }

  void selectLanguage(SummaryLanguage language) {
    if (language == _language) return;
    _language = language;
    _clear();
  }

  /// Asks for a summary of the chosen class, month and language.
  Future<void> generate() async {
    final schoolClass = _schoolClass;
    if (schoolClass == null || _loading) return;
    _loading = true;
    _result = null;
    _error = null;
    _rating = null;
    _notify();
    try {
      _result = await service.generate(
        schoolClass: schoolClass,
        month: _month,
        language: _language,
        uid: uid,
      );
    } catch (error) {
      debugPrint('Could not load attendance for the summary: $error');
      _error = error;
    } finally {
      _loading = false;
      _notify();
    }
  }

  /// Saves the user's [rating] of the summary shown.
  Future<void> rate(SummaryRating rating) async {
    final summary = switch (_result) {
      AiSummarySuccess(:final summary) => summary,
      _ => null,
    };
    if (summary == null) return;
    _rating = rating;
    _notify();
    await service.rate(summary, uid, rating);
  }

  void _clear() {
    _result = null;
    _error = null;
    _rating = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
