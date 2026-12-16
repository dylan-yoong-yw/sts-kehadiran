import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/attendance_register.dart';
import '../models/monthly_attendance_stats.dart';
import '../models/monthly_summary.dart';
import '../models/school_class.dart';
import 'ai_client.dart';
import 'ai_prompt.dart';
import 'attendance_stats_calculator.dart';
import 'pii_guard.dart';
import 'register_service.dart';
import 'student_code_mapper.dart';
import 'student_service.dart';
import 'summary_repository.dart';
import 'summary_validator.dart';

/// Why a summary could not be shown, with the message for the user
/// (FR-AI-01 exceptions, FR-AI-03).
enum AiFailure {
  noRecords('No attendance recorded for this month.', canRetry: false),
  offline('You are offline. Showing attendance statistics instead.'),
  quotaReached(
    'Daily AI limit reached (5 per day). Showing attendance statistics '
    'instead. Try again tomorrow.',
    canRetry: false,
  ),
  timeout(
    'The AI took too long to reply. Showing attendance statistics instead.',
  ),
  unavailable(
    'AI summary is not available right now. Showing attendance statistics '
    'instead.',
  ),
  busy(
    'The AI service is busy. Please try again in a few minutes. Showing '
    'attendance statistics instead.',
  ),
  unverified(
    'The AI summary could not be checked, so it is not shown. Showing '
    'attendance statistics instead.',
  );

  const AiFailure(this.message, {this.canRetry = true});

  final String message;

  /// False when trying again cannot help: no records, or the daily limit
  /// reached (Retry is disabled until the next day).
  final bool canRetry;
}

/// The outcome of asking for a summary.
sealed class AiSummaryResult {
  const AiSummaryResult({required this.stats, required this.names});

  /// The app's own counts for the month (FR-AI-02).
  final MonthlyAttendanceStats stats;

  /// Student names by ID, to show the students below 80% on the phone.
  final Map<String, String> names;
}

/// A checked summary to show (FR-AI-01).
class AiSummarySuccess extends AiSummaryResult {
  const AiSummarySuccess({
    required this.summary,
    required this.reused,
    required super.stats,
    required super.names,
  });

  final MonthlySummary summary;

  /// True when the saved summary was reused because the attendance has not
  /// changed, without asking the AI or using the daily limit.
  final bool reused;
}

/// No new summary: show [failure]'s message, the statistics and, if any,
/// the last saved summary (FR-AI-03).
class AiSummaryFallback extends AiSummaryResult {
  const AiSummaryFallback({
    required this.failure,
    required super.stats,
    required super.names,
    this.lastSummary,
  });

  final AiFailure failure;
  final MonthlySummary? lastSummary;
}

/// Writes a monthly attendance summary for a class (FR-AI-01), preparing
/// the data without student names (FR-AI-02) and falling back to the app's
/// own statistics whenever the AI cannot help (FR-AI-03).
///
/// Steps: load the month's registers → count them → reuse the saved
/// summary if the counts have not changed → check the daily limit →
/// replace names with codes and check for personal data → ask the AI
/// (10 s timeout) → check every number → put names back → save.
class AiSummaryService {
  AiSummaryService({
    required this.registerService,
    required this.studentService,
    required this.aiClient,
    required this.summaryRepository,
    DateTime Function()? now,
    this.timeout = const Duration(seconds: 10),
  }) : _now = now ?? DateTime.now;

  /// Most AI requests one user may make in a day (NFR-AI-03, C-04).
  static const dailyLimit = 5;

  /// How long to wait for the AI before giving up (NFR-09, NFR-AI-02).
  final Duration timeout;

  final RegisterService registerService;
  final StudentService studentService;
  final AiClient aiClient;
  final SummaryRepository summaryRepository;
  final DateTime Function() _now;

  /// A summary of [schoolClass]'s attendance in the month of [month], in
  /// [language], asked for by [uid]. Never throws for AI problems: they
  /// come back as an [AiSummaryFallback]. Errors loading the attendance
  /// itself are rethrown, for the screen's own error message.
  Future<AiSummaryResult> generate({
    required SchoolClass schoolClass,
    required DateTime month,
    required SummaryLanguage language,
    required String uid,
  }) async {
    final first = DateTime(month.year, month.month);
    final registers = await _monthOf(schoolClass.id, first);
    final previous = await _monthOf(
      schoolClass.id,
      DateTime(first.year, first.month - 1),
    );
    final students = await studentService
        .watchStudents(schoolClass.id, includeArchived: true)
        .first;
    final names = {for (final s in students) s.id: s.name};

    final stats = AttendanceStatsCalculator.compute(
      classId: schoolClass.id,
      className: schoolClass.name,
      month: first,
      registers: registers,
      previousMonth: previous,
    );
    AiSummaryFallback fallback(AiFailure failure, [MonthlySummary? last]) =>
        AiSummaryFallback(
          failure: failure,
          stats: stats,
          names: names,
          lastSummary: last,
        );

    if (stats.schoolDays == 0) return fallback(AiFailure.noRecords);

    final anonymised = StudentCodeMapper.anonymise(
      stats,
      language: language.code,
    );
    final key = statsKey(anonymised.payload);
    final saved = await summaryRepository.find(schoolClass.id, first, language);
    if (saved != null && saved.statsKey == key) {
      return AiSummarySuccess(
        summary: saved,
        reused: true,
        stats: stats,
        names: names,
      );
    }

    final today = _now();
    if (await summaryRepository.requestsOn(uid, today) >= dailyLimit) {
      return fallback(AiFailure.quotaReached, saved);
    }

    try {
      PiiGuard.check(anonymised.payload, students);
    } on PiiFoundException catch (error) {
      debugPrint('AI request not sent: $error');
      return fallback(AiFailure.unavailable, saved);
    }

    // Counted before asking, so failed or slow requests count too and the
    // free tier is protected (C-04).
    await summaryRepository.addRequest(uid, today);

    final String reply;
    try {
      reply = await aiClient
          .generate(
            systemInstruction: AiPrompt.systemInstruction(language),
            prompt: AiPrompt.prompt(anonymised.payload),
          )
          .timeout(timeout);
    } on TimeoutException {
      return fallback(AiFailure.timeout, saved);
    } on AiUnavailableException catch (error) {
      debugPrint('AI summary failed: $error');
      return fallback(switch (error.problem) {
        AiProblem.offline => AiFailure.offline,
        AiProblem.busy => AiFailure.busy,
        AiProblem.error || AiProblem.blocked => AiFailure.unavailable,
      }, saved);
    } catch (error) {
      debugPrint('AI summary failed: $error');
      return fallback(AiFailure.unavailable, saved);
    }

    if (reply.trim().isEmpty ||
        !SummaryValidator.isValid(reply, anonymised.payload)) {
      return fallback(AiFailure.unverified, saved);
    }

    final summary = MonthlySummary(
      classId: schoolClass.id,
      className: schoolClass.name,
      month: first,
      language: language,
      text: StudentCodeMapper.restoreNames(reply.trim(), anonymised, {
        for (final s in students) s.id: s,
      }),
      statsKey: key,
      generatedBy: uid,
      generatedAt: _now(),
    );
    await summaryRepository.save(summary);
    return AiSummarySuccess(
      summary: summary,
      reused: false,
      stats: stats,
      names: names,
    );
  }

  /// Saves [uid]'s rating of [summary].
  Future<void> rate(MonthlySummary summary, String uid, SummaryRating rating) =>
      summaryRepository.rate(summary.id, uid, rating);

  Future<List<AttendanceRegister>> _monthOf(String classId, DateTime month) =>
      registerService.watchRegisters(classId, month).first;

  /// A short fingerprint of the statistics in [payload] (FNV-1a over its
  /// JSON, without the language), the same on every phone and run.
  static String statsKey(Map<String, Object?> payload) {
    final data = Map<String, Object?>.of(payload)..remove('language');
    var hash = 0x811c9dc5;
    for (final unit in utf8.encode(jsonEncode(data))) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
