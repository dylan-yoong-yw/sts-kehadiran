import 'day_submissions.dart';

/// What an agenda item counts: registers awaiting processing (FR-08) and
/// classes that have not submitted today's attendance (FR-05).
enum AgendaItemKind { awaitingProcessing, notSubmitted }

/// One line of the admin's "Today's agenda".
class AgendaItem {
  const AgendaItem({required this.kind, required this.count});

  final AgendaItemKind kind;
  final int count;

  /// e.g. "3 registers awaiting processing".
  String get text => switch (kind) {
    AgendaItemKind.awaitingProcessing =>
      '$count ${count == 1 ? 'register' : 'registers'} awaiting processing',
    AgendaItemKind.notSubmitted =>
      '$count ${count == 1 ? 'class' : 'classes'} not yet submitted today',
  };
}

/// How many of the classes expected to submit today have done so (FR-05).
class SubmissionProgress {
  const SubmissionProgress({required this.submitted, required this.expected});

  final int submitted;

  /// Classes with a teacher assigned.
  final int expected;

  /// e.g. "5 of 7 classes submitted today".
  String get text =>
      '$submitted of $expected ${expected == 1 ? 'class' : 'classes'} '
      'submitted today';
}

/// The admin's agenda for today.
class AdminAgenda {
  const AdminAgenda(this.items, {this.progress});

  /// The agenda for [day]: the same counts the submissions screen shows.
  factory AdminAgenda.forDay(DaySubmissions day) => AdminAgenda(
    progress: day.expectedCount == 0
        ? null
        : SubmissionProgress(
            submitted: day.submittedCount,
            expected: day.expectedCount,
          ),
    [
      AgendaItem(
        kind: AgendaItemKind.awaitingProcessing,
        count: day.awaitingProcessing,
      ),
      AgendaItem(
        kind: AgendaItemKind.notSubmitted,
        count: day.notSubmitted.length,
      ),
    ],
  );

  final List<AgendaItem> items;

  /// Shown even when nothing needs attention; null when no class has a
  /// teacher, so none is expected to submit.
  final SubmissionProgress? progress;

  /// Items that need attention; a count of zero is not shown.
  List<AgendaItem> get pending =>
      items.where((item) => item.count > 0).toList();
}
