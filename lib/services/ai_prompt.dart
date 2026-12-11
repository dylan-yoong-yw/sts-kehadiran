import 'dart:convert';

import '../models/monthly_summary.dart';

/// The instructions and data sent to the AI for a monthly summary
/// (FR-AI-01, FR-AI-02 step 4). The data is the anonymised payload from
/// `StudentCodeMapper`: codes and numbers only.
abstract final class AiPrompt {
  /// Raised when the wording of the instructions changes, so saved
  /// summaries can be traced to the prompt that wrote them.
  static const version = 1;

  /// The fixed instructions, in English for the model; [language] decides
  /// the language of the reply.
  static String systemInstruction(SummaryLanguage language) =>
      'You write a short monthly attendance summary for a teacher at a '
      'Malaysian secondary school. Write in ${language.label}, in plain '
      'text without headings, lists or markdown, in at most 150 words. '
      'Use only the data given. State the class attendance rate, the change '
      'from last month if given, the students below 80% attendance with '
      'their rates, and the days with the most absences. Refer to students '
      'only by their codes (for example S01). Copy every number exactly as '
      'it appears in the data, with one decimal place for percentages, and '
      'do not calculate new numbers. Do not guess reasons for absences.';

  /// The data part of the prompt.
  static String prompt(Map<String, Object?> payload) =>
      'Attendance data (JSON):\n${jsonEncode(payload)}';
}
