import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/date_format.dart';
import '../../core/theme.dart';
import '../../models/attendance_register.dart';
import '../../models/day_submissions.dart';
import '../../models/school_class.dart';
import '../../services/attendance_service.dart';
import '../../services/class_service.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/section_app_bar.dart';
import 'register_screen.dart';

/// The registers submitted on one day, today by default (FR-05, design
/// 9_attendanceAdmin2): those still to key in first, then processed ones,
/// then the classes that have not submitted. Updates live as registers
/// arrive or are processed.
class SubmissionsScreen extends StatefulWidget {
  const SubmissionsScreen({super.key, required this.adminUid, this.now});

  /// The signed-in admin, passed on to [RegisterScreen].
  final String adminUid;

  /// Clock for "today"; overridable in tests.
  final DateTime Function()? now;

  /// Opens the submissions screen on [navigator].
  static Future<void> open(
    NavigatorState navigator, {
    required String adminUid,
    DateTime Function()? now,
  }) => navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => SubmissionsScreen(adminUid: adminUid, now: now),
    ),
  );

  @override
  State<SubmissionsScreen> createState() => _SubmissionsScreenState();
}

class _SubmissionsScreenState extends State<SubmissionsScreen> {
  late DateTime _day;
  StreamSubscription<List<AttendanceRegister>>? _registersSub;
  StreamSubscription<List<SchoolClass>>? _classesSub;
  List<AttendanceRegister>? _registers;
  List<SchoolClass>? _classes;
  Object? _error;

  DateTime get _today {
    final now = (widget.now ?? DateTime.now)();
    return DateTime(now.year, now.month, now.day);
  }

  bool get _isToday => _day == _today;

  @override
  void initState() {
    super.initState();
    _day = _today;
    _listenToRegisters();
    _listenToClasses();
  }

  @override
  void dispose() {
    _registersSub?.cancel();
    _classesSub?.cancel();
    super.dispose();
  }

  void _onError(Object error) {
    debugPrint('Could not load submissions: $error');
    if (mounted) setState(() => _error = error);
  }

  void _listenToRegisters() {
    _registersSub?.cancel();
    _registers = null;
    _registersSub = context
        .read<AttendanceService>()
        .watchRegistersOn(_day)
        .listen(
          (registers) => setState(() => _registers = registers),
          onError: _onError,
        );
  }

  void _listenToClasses() {
    _classesSub?.cancel();
    _classes = null;
    _classesSub = context.read<ClassService>().watchClasses().listen(
      (classes) => setState(() => _classes = classes),
      onError: _onError,
    );
  }

  void _retry() => setState(() {
    _error = null;
    _listenToRegisters();
    _listenToClasses();
  });

  void _showDay(DateTime day) {
    if (day == _day) return;
    setState(() {
      _day = day;
      _listenToRegisters();
    });
  }

  Future<void> _pickDay() async {
    final today = _today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(today.year - 2),
      lastDate: today,
      helpText: 'Choose a day',
    );
    if (picked != null && mounted) {
      _showDay(DateTime(picked.year, picked.month, picked.day));
    }
  }

  void _open(AttendanceRegister register) => RegisterScreen.open(
    Navigator.of(context),
    register: register,
    adminUid: widget.adminUid,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Attendance'),
    body: ListView(
      key: const Key('submissions-scroll'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        8,
        AppSpacing.screen,
        AppSpacing.section,
      ),
      children: [
        _DayHeader(
          day: _day,
          isToday: _isToday,
          onPickDay: _pickDay,
          onToday: () => _showDay(_today),
        ),
        const SizedBox(height: AppSpacing.section),
        ..._lists(),
        const SizedBox(height: AppSpacing.section),
        const _ReportButtons(),
      ],
    ),
  );

  List<Widget> _lists() {
    if (_error != null) {
      return [
        LoadError(message: 'Couldn’t load submissions.', onRetry: _retry),
      ];
    }
    final registers = _registers, classes = _classes;
    if (registers == null || classes == null) {
      return const [LoadingIndicator(label: 'Loading submissions')];
    }
    final day = DaySubmissions.from(registers, classes);
    return [
      _SectionHeading('Submitted (${day.registers.length})'),
      if (day.registers.isEmpty)
        const EmptyMessage(
          icon: Icons.inbox_outlined,
          message: 'No registers submitted for this day yet.',
        )
      else
        for (final register in day.registers)
          _RegisterTile(
            key: Key('register-${register.id}'),
            register: register,
            onTap: () => _open(register),
          ),
      const SizedBox(height: AppSpacing.section),
      _SectionHeading('Not yet submitted (${day.notSubmitted.length})'),
      if (day.notSubmitted.isNotEmpty)
        for (final schoolClass in day.notSubmitted)
          _MissingTile(
            key: Key('missing-${schoolClass.id}'),
            schoolClass: schoolClass,
          )
      else if (classes.any((c) => c.isAssigned))
        const EmptyMessage(
          icon: Icons.check_circle_outline,
          message: 'Every class has submitted.',
        )
      else
        const EmptyMessage(
          icon: Icons.info_outline_rounded,
          message: 'No classes have a teacher assigned yet.',
        ),
    ];
  }
}

/// "Today's submission" (or "Submissions") with the date and the controls
/// to choose another day.
class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.day,
    required this.isToday,
    required this.onPickDay,
    required this.onToday,
  });

  final DateTime day;
  final bool isToday;
  final VoidCallback onPickDay;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            isToday ? 'Today’s submission' : 'Submissions',
            style: text.headlineSmall,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          DateFormats.dayMonthYear(day),
          key: const Key('submissions-date'),
          style: text.bodyLarge?.copyWith(color: AppColors.navyMuted),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('pick-date'),
              onPressed: onPickDay,
              icon: const Icon(Icons.calendar_month_outlined),
              label: const Text('Change date'),
            ),
            if (!isToday)
              TextButton(
                key: const Key('back-to-today'),
                onPressed: onToday,
                child: const Text('Back to today'),
              ),
          ],
        ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

/// A submitted register: class and time. Processed ones are greyed and
/// say "Processed", so the state never depends on colour alone.
class _RegisterTile extends StatelessWidget {
  const _RegisterTile({super.key, required this.register, required this.onTap});

  final AttendanceRegister register;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final processed = register.isProcessed;
    final submittedAt = register.submittedAt;
    final secondary = processed ? AppColors.processedText : AppColors.navyMuted;
    // With large text, "Processed" goes under the time instead of beside
    // it, where it would break mid-word.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.5;
    const processedIcon = Icon(
      Icons.task_alt_rounded,
      size: 20,
      color: AppColors.processedText,
    );
    final processedText = Text(
      'Processed',
      style: text.bodyMedium?.copyWith(
        color: AppColors.processedText,
        fontStyle: FontStyle.italic,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: Card(
            color: processed ? AppColors.processedSurface : AppColors.surface,
            elevation: processed ? 0 : 1,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              register.className,
                              style: text.titleSmall?.copyWith(
                                color: processed
                                    ? AppColors.processedText
                                    : AppColors.navy,
                              ),
                            ),
                            Text(
                              submittedAt == null
                                  ? 'Submitted'
                                  : 'Submitted ${DateFormats.time(submittedAt)}',
                              style: text.bodySmall?.copyWith(color: secondary),
                            ),
                            if (processed && stacked)
                              Row(
                                children: [
                                  processedIcon,
                                  const SizedBox(width: 4),
                                  Flexible(child: processedText),
                                ],
                              ),
                          ],
                        ),
                      ),
                      if (processed && !stacked) ...[
                        const SizedBox(width: 8),
                        processedIcon,
                        const SizedBox(width: 4),
                        Flexible(child: processedText),
                      ],
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded, color: secondary),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An assigned class with no register for the day.
class _MissingTile extends StatelessWidget {
  const _MissingTile({super.key, required this.schoolClass});

  final SchoolClass schoolClass;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(schoolClass.name, style: text.titleSmall),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.hourglass_empty_rounded,
                    size: 20,
                    color: AppColors.late,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Not submitted',
                      style: text.labelLarge?.copyWith(color: AppColors.late),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The report buttons from the design, disabled until reports and AI
/// summaries are built (FR-AI-01, by another team member).
class _ReportButtons extends StatelessWidget {
  const _ReportButtons();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FilledButton.icon(
        key: const Key('monthly-report'),
        onPressed: null,
        icon: const Icon(Icons.calendar_view_month_rounded),
        label: const Text('Generate Monthly Report'),
      ),
      const SizedBox(height: 8),
      FilledButton.icon(
        key: const Key('summary'),
        onPressed: null,
        icon: const Icon(Icons.summarize_outlined),
        label: const Text('Generate Summary'),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: AppColors.navyMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Coming soon: reports and summaries are not available yet.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.navyMuted),
            ),
          ),
        ],
      ),
    ],
  );
}
