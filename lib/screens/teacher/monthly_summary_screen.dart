import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/date_format.dart';
import '../../core/theme.dart';
import '../../models/absent_student.dart';
import '../../models/monthly_attendance_stats.dart';
import '../../models/monthly_summary.dart';
import '../../models/school_class.dart';
import '../../services/ai_client.dart';
import '../../services/ai_summary_service.dart';
import '../../services/my_classes_service.dart';
import '../../services/register_service.dart';
import '../../services/student_service.dart';
import '../../services/summary_repository.dart';
import '../../state/ai_summary_controller.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/section_app_bar.dart';

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];

/// Attendance → Monthly AI Summary (UI-04; FR-AI-01, FR-AI-03): the
/// teacher picks a class, month and language and taps "Generate AI
/// Summary". Shows the checked summary with its "AI-generated" label, or a
/// message with the app's own statistics when the AI cannot help.
class MonthlySummaryScreen extends StatefulWidget {
  const MonthlySummaryScreen({
    super.key,
    required this.uid,
    this.initialClassId,
    this.now,
  });

  static const title = 'Monthly AI Summary';

  /// The signed-in teacher, who the daily limit counts.
  final String uid;

  /// The class chosen on the Attendance tab, chosen here too.
  final String? initialClassId;

  /// Clock for the current month; overridable in tests.
  final DateTime Function()? now;

  @override
  State<MonthlySummaryScreen> createState() => _MonthlySummaryScreenState();
}

class _MonthlySummaryScreenState extends State<MonthlySummaryScreen> {
  late final AiSummaryController _controller;
  late final Stream<List<SchoolClass>> _classes;

  @override
  void initState() {
    super.initState();
    _controller = AiSummaryController(
      service: AiSummaryService(
        registerService: context.read<RegisterService>(),
        studentService: context.read<StudentService>(),
        aiClient: context.read<AiClient>(),
        summaryRepository: context.read<SummaryRepository>(),
        now: widget.now,
      ),
      uid: widget.uid,
      now: widget.now,
    );
    _classes = context.read<MyClassesService>().watchMyClasses();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: MonthlySummaryScreen.title),
    body: StreamBuilder<List<SchoolClass>>(
      stream: _classes,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.screen),
            child: EmptyMessage(
              icon: Icons.error_outline_rounded,
              message: 'Couldn’t load your classes.',
            ),
          );
        }
        final classes = snapshot.data;
        if (classes == null) {
          return const LoadingIndicator(label: 'Loading your classes');
        }
        if (classes.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.screen),
            child: EmptyMessage(
              icon: Icons.info_outline_rounded,
              message: 'You are not assigned to a class yet.',
            ),
          );
        }
        if (_controller.schoolClass == null ||
            !classes.any((c) => c.id == _controller.schoolClass!.id)) {
          // Chosen during build, so without notifying listeners.
          _controller.initClass(
            classes.firstWhere(
              (c) => c.id == widget.initialClassId,
              orElse: () => classes.first,
            ),
          );
        }
        return ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => _buildBody(context, classes),
        );
      },
    ),
  );

  Widget _buildBody(BuildContext context, List<SchoolClass> classes) {
    final controller = _controller;
    final month = controller.month;
    return ListView(
      // Starts a section's gap below the app bar, so the Class field's
      // label is not cut off by it.
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.section + 8,
        AppSpacing.screen,
        AppSpacing.section,
      ),
      children: [
        DropdownButtonFormField<String>(
          initialValue: controller.schoolClass?.id,
          decoration: const InputDecoration(labelText: 'Class'),
          items: [
            for (final c in classes)
              DropdownMenuItem(value: c.id, child: Text(c.name)),
          ],
          onChanged: controller.loading
              ? null
              : (id) => controller.selectClass(
                  classes.firstWhere((c) => c.id == id),
                ),
        ),
        const SizedBox(height: AppSpacing.section),
        Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              color: AppColors.navy,
              icon: const Icon(Icons.chevron_left_rounded),
              onPressed: controller.loading
                  ? null
                  : () => controller.moveMonth(-1),
            ),
            Expanded(
              child: Text(
                '${_monthNames[month.month - 1]} ${month.year}',
                key: const Key('summary-month'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              color: AppColors.navy,
              icon: const Icon(Icons.chevron_right_rounded),
              onPressed: controller.loading || !controller.canGoForward
                  ? null
                  : () => controller.moveMonth(1),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.section),
        SegmentedButton<SummaryLanguage>(
          segments: [
            for (final language in SummaryLanguage.values)
              ButtonSegment(value: language, label: Text(language.label)),
          ],
          selected: {controller.language},
          onSelectionChanged: controller.loading
              ? null
              : (selected) => controller.selectLanguage(selected.single),
        ),
        const SizedBox(height: AppSpacing.section),
        FilledButton.icon(
          onPressed: controller.loading ? null : controller.generate,
          icon: const Icon(Icons.auto_awesome_rounded),
          label: const Text('Generate AI Summary'),
        ),
        const SizedBox(height: AppSpacing.section),
        ..._buildResult(context),
      ],
    );
  }

  List<Widget> _buildResult(BuildContext context) {
    final controller = _controller;
    if (controller.loading) {
      return const [LoadingIndicator(label: 'Generating summary')];
    }
    if (controller.error != null) {
      return [
        LoadError(
          message: 'Couldn’t load attendance for this month.',
          onRetry: controller.generate,
        ),
      ];
    }
    return switch (controller.result) {
      null => const [],
      final AiSummarySuccess success => [
        _SummaryCard(
          summary: success.summary,
          note: success.reused
              ? 'Saved summary: the attendance has not changed since.'
              : null,
          rating: controller.rating,
          onRate: controller.rate,
        ),
      ],
      final AiSummaryFallback fallback => [
        _MessageCard(message: fallback.failure.message),
        if (fallback.failure != AiFailure.noRecords) ...[
          const SizedBox(height: AppSpacing.section),
          _StatsCard(stats: fallback.stats, names: fallback.names),
        ],
        if (fallback.failure.canRetry) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: controller.generate,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
        if (fallback.lastSummary case final last?) ...[
          const SizedBox(height: AppSpacing.section),
          Text(
            'Last saved summary',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          _SummaryCard(summary: last),
        ],
      ],
    };
  }
}

/// A checked AI summary with its label, date, Copy and rating buttons.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.summary,
    this.note,
    this.rating,
    this.onRate,
  });

  final MonthlySummary summary;
  final String? note;
  final SummaryRating? rating;

  /// Null hides the rating buttons, e.g. for an older summary.
  final ValueChanged<SummaryRating>? onRate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Chip(
              avatar: Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text('AI-generated – please check'),
            ),
            const SizedBox(height: 12),
            SelectableText(summary.text, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 12),
            Text(
              'Generated ${DateFormats.short(summary.generatedAt)} · '
              '${summary.language.label}',
              style: theme.textTheme.bodySmall,
            ),
            if (note != null) ...[
              const SizedBox(height: 4),
              Text(note!, style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: summary.text));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Summary copied')),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copy'),
                ),
                const Spacer(),
                if (onRate case final onRate?) ...[
                  IconButton(
                    tooltip: 'Helpful',
                    isSelected: rating == SummaryRating.up,
                    icon: const Icon(Icons.thumb_up_outlined),
                    selectedIcon: const Icon(Icons.thumb_up_rounded),
                    onPressed: () => onRate(SummaryRating.up),
                  ),
                  IconButton(
                    tooltip: 'Not helpful',
                    isSelected: rating == SummaryRating.down,
                    icon: const Icon(Icons.thumb_down_outlined),
                    selectedIcon: const Icon(Icons.thumb_down_rounded),
                    onPressed: () => onRate(SummaryRating.down),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Why no new summary is shown (FR-AI-03).
class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: AppColors.blue),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              key: const Key('summary-message'),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The app's own statistics for the month, shown instead of the AI
/// summary (FR-AI-03). Names are shown here because nothing leaves the
/// phone.
class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.stats, required this.names});

  final MonthlyAttendanceStats stats;
  final Map<String, String> names;

  static String _percent(double? value) =>
      value == null ? '–' : '${value.toStringAsFixed(1)}%';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final change = stats.changeFromPrevious;
    final low = stats.lowAttendance;
    final days = stats.topAbsenceDates();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Attendance statistics', style: theme.textTheme.titleSmall),
            const SizedBox(height: 12),
            Text('Class attendance: ${_percent(stats.classRate)}'),
            if (change != null)
              Text(
                'Change from last month: '
                '${change >= 0 ? '+' : '−'}'
                '${change.abs().toStringAsFixed(1)} points',
              ),
            Text('School days recorded: ${stats.schoolDays}'),
            const SizedBox(height: 12),
            Text('Below 80% attendance', style: theme.textTheme.titleSmall),
            if (low.isEmpty)
              const Text('None')
            else
              for (final student in low)
                Text(
                  '${names[student.studentId] ?? transferredStudentName}: '
                  '${_percent(student.rate)}',
                ),
            if (days.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Most absences', style: theme.textTheme.titleSmall),
              for (final day in days)
                Text(
                  '${DateFormats.dayMonthYear(day)}: '
                  '${stats.absencesByDate[day]} absent',
                ),
            ],
          ],
        ),
      ),
    );
  }
}
