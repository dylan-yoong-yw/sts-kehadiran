import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/date_format.dart';
import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../models/attendance_register.dart';
import '../../models/attendance_status.dart';
import '../../models/student.dart';
import '../../services/register_service.dart';
import '../../services/save_result.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/dashboard_widgets.dart';
import '../../widgets/section_app_bar.dart';
import '../../widgets/student_form_dialog.dart';
import 'profile_screen.dart';

/// Student profile and monthly attendance history (FR-02, FR-04): who they
/// are, who to contact, and their marks for one month at a time.
///
/// Teachers and admins can edit the student's details from the menu; each
/// saves through their own service ([onEdit]). The admin's other actions
/// (archive, transfer, delete) are in Manage Classes and the Classes menu.
class StudentDetailsScreen extends StatefulWidget {
  const StudentDetailsScreen({
    super.key,
    required this.student,
    required this.className,
    required this.onEdit,
    this.now = DateTime.now,
  });

  final Student student;
  final String className;

  /// Saves the edited details; throws when they are refused.
  final Future<SaveResult> Function(StudentFormValues values) onEdit;

  /// Clock for the current month; overridable in tests.
  final DateTime Function() now;

  static const notRecorded = 'Not recorded';

  /// How many years before this one the month switcher goes back.
  static const yearsBack = 5;

  static Future<void> open(
    NavigatorState navigator, {
    required Student student,
    required String className,
    required Future<SaveResult> Function(StudentFormValues values) onEdit,
  }) => navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => StudentDetailsScreen(
        student: student,
        className: className,
        onEdit: onEdit,
      ),
    ),
  );

  static String spokenDigits(String phone) =>
      phone.replaceAll(' ', '').split('').join(' ');

  @override
  State<StudentDetailsScreen> createState() => _StudentDetailsScreenState();
}

class _StudentDetailsScreenState extends State<StudentDetailsScreen> {
  late Student _student;

  /// The month shown, as its first day.
  late DateTime _month;
  late Stream<List<AttendanceRegister>> _registers;

  @override
  void initState() {
    super.initState();
    _student = widget.student;
    final now = widget.now();
    _month = DateTime(now.year, now.month);
    _watch();
  }

  void _watch() {
    try {
      _registers = context.read<RegisterService>().watchRegisters(
        widget.student.classId,
        _month,
      );
    } on ProviderNotFoundException {
      _registers = Stream.value(const []);
    }
  }

  /// Future months have no attendance.
  bool get _canGoForward {
    final now = widget.now();
    return _month.isBefore(DateTime(now.year, now.month));
  }

  bool get _canGoBack => _month.isAfter(
    DateTime(widget.now().year - StudentDetailsScreen.yearsBack),
  );

  void _moveMonth(int by) => setState(() {
    _month = DateTime(_month.year, _month.month + by);
    _watch();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: SectionAppBar(
      title: 'Student Details',
      actions: [
        PopupMenuButton<void>(
          key: const Key('student-menu'),
          tooltip: 'More options',
          icon: Icon(Icons.more_vert_rounded, color: AppColors.navy),
          itemBuilder: (_) => [
            PopupMenuItem(
              key: const Key('edit-student-information'),
              onTap: _editStudent,
              child: const Row(
                children: [
                  Icon(Icons.edit_outlined),
                  SizedBox(width: 12),
                  Flexible(child: Text('Edit')),
                ],
              ),
            ),
          ],
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          key: const Key('student-details-scroll'),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            _HeaderCard(student: _student, className: widget.className),
            const SizedBox(height: AppSpacing.section),
            _ContactCard(
              student: _student,
              onCopy: () => _copyPhone(context, _student.guardianPhone.trim()),
            ),
            const SizedBox(height: AppSpacing.section),
            StreamBuilder<List<AttendanceRegister>>(
              stream: _registers,
              builder: _attendance,
            ),
          ],
        ),
      ),
    ),
  );

  /// The month's counts and, once loaded, its log.
  Widget _attendance(
    BuildContext context,
    AsyncSnapshot<List<AttendanceRegister>> snapshot,
  ) {
    // After a change of month the snapshot still holds the last month's
    // registers until the new ones arrive.
    final loading = snapshot.connectionState == ConnectionState.waiting;
    final days = loading || snapshot.hasError
        ? null
        : <_Day>[
            for (final register
                in snapshot.data ?? const <AttendanceRegister>[])
              if (register.entries[_student.id] case final status?)
                (date: register.date, status: status),
          ];
    days?.sort((a, b) => b.date.compareTo(a.date));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionCard(
          label: 'Attendance',
          trailing: _MonthSwitcher(
            month: _month,
            onPrevious: _canGoBack ? () => _moveMonth(-1) : null,
            onNext: _canGoForward ? () => _moveMonth(1) : null,
          ),
          children: [
            if (days != null)
              _MonthCounts(days: days)
            else if (loading)
              const LoadingIndicator(label: 'Loading attendance')
            else
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Attendance history is unavailable.'),
              ),
          ],
        ),
        if (days != null) ...[
          const SizedBox(height: AppSpacing.section),
          _SectionCard(
            label: 'Recent log',
            children: [
              if (days.isEmpty)
                const EmptyMessage(
                  icon: Icons.event_busy_rounded,
                  message: 'No attendance records for this month.',
                )
              else
                for (final (i, day) in days.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _DayRow(day: day),
                ],
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _editStudent() async {
    late SaveResult result;
    final saved = await StudentFormDialog.show(
      context,
      student: _student,
      onSave: (values) async {
        result = await widget.onEdit(values);
        if (!mounted) return;
        // Shown as the service stores it.
        setState(() {
          _student = Student(
            id: _student.id,
            classId: _student.classId,
            name: values.name.trim(),
            guardianName: values.guardianName.trim(),
            guardianPhone:
                normaliseMalaysianPhone(values.guardianPhone) ??
                values.guardianPhone.trim(),
            status: _student.status,
          );
        });
      },
    );
    if (!saved || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(savedMessage(result, sent: 'Student information saved.')),
      ),
    );
  }

  Future<void> _copyPhone(BuildContext context, String phone) async {
    await Clipboard.setData(ClipboardData(text: phone));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Emergency phone copied.')));
  }
}

/// The student's mark on one school day.
typedef _Day = ({DateTime date, AttendanceStatus status});

/// Text this much larger than normal is stacked rather than side by side.
bool _stacks(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) >= 1.5;

/// A card with a small grey [label], which is a heading for screen readers,
/// and [trailing] at the right of it, or under it when they do not fit.
class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.label,
    required this.children,
    this.trailing,
  });

  final String label;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DashboardCard(
    color: AppColors.surface,
    padding: const EdgeInsets.all(AppSpacing.section),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              container: true,
              header: true,
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.navyMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );
}

/// The student's initials (there is no photo), name, class and status.
class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.student, required this.className});

  final Student student;
  final String className;

  @override
  Widget build(BuildContext context) {
    final active = student.status == StudentStatus.active;
    return DashboardCard(
      color: AppColors.surface,
      padding: const EdgeInsets.all(AppSpacing.section),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              key: const Key('student-initials'),
              width: 64,
              height: 64,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.blueTint,
                shape: BoxShape.circle,
              ),
              // Scaled to fit the circle at any system font size.
              child: FittedBox(
                child: Text(
                  ProfileScreen.initialsOf(student.name),
                  style: TextStyle(
                    color: AppColors.blue,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  container: true,
                  header: true,
                  child: Text(
                    student.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Tag(
                      text: className,
                      semanticsLabel: 'Class $className',
                      color: AppColors.processedText,
                      background: AppColors.processedSurface,
                    ),
                    _Tag(
                      key: const Key('student-status'),
                      text: switch (student.status) {
                        StudentStatus.active => 'Active',
                        StudentStatus.archived => 'Archived',
                        StudentStatus.pastStudent => 'Past student',
                      },
                      icon: active
                          ? Icons.check_circle_rounded
                          : Icons.archive_outlined,
                      color: active
                          ? AppColors.present
                          : AppColors.processedText,
                      background: active
                          ? AppColors.presentTint
                          : AppColors.processedSurface,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A short word on a tinted background, with an icon where the colour
/// carries a meaning, so it never depends on colour alone.
class _Tag extends StatelessWidget {
  const _Tag({
    super.key,
    required this.text,
    required this.color,
    required this.background,
    this.icon,
    this.semanticsLabel,
  });

  /// A mark, e.g. "Absent".
  _Tag.status(AttendanceStatus status)
    : this(
        text: status.label,
        icon: status.icon,
        color: status.color,
        background: status.tint,
      );

  final String text;
  final String? semanticsLabel;
  final IconData? icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon case final icon?) ...[
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              semanticsLabel: semanticsLabel,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

extension on AttendanceStatus {
  Color get tint => switch (this) {
    AttendanceStatus.present => AppColors.presentTint,
    AttendanceStatus.absent => AppColors.absentTint,
    AttendanceStatus.late => AppColors.lateTint,
  };
}

/// The guardian and their phone number, with a button to copy it.
class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.student, required this.onCopy});

  final Student student;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    const notRecorded = StudentDetailsScreen.notRecorded;
    final text = Theme.of(context).textTheme;
    final guardian = student.guardianName.trim();
    final phone = student.guardianPhone.trim();
    final copy = IconButton.outlined(
      key: const Key('copy-phone'),
      tooltip: 'Copy phone number',
      onPressed: onCopy,
      style: IconButton.styleFrom(
        minimumSize: const Size.square(48),
        foregroundColor: AppColors.navy,
        side: BorderSide(color: AppColors.fieldBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: const Icon(Icons.copy_rounded, size: 20),
    );
    final number = _ContactLine(
      icon: Icons.phone_outlined,
      semanticsLabel:
          'Phone: ${phone.isEmpty ? notRecorded : StudentDetailsScreen.spokenDigits(phone)}',
      child: Text(
        phone.isEmpty ? notRecorded : displayMalaysianPhone(phone),
        style: text.bodyLarge,
      ),
    );
    return _SectionCard(
      label: 'Emergency contact',
      children: [
        _ContactLine(
          icon: Icons.person_outline_rounded,
          semanticsLabel:
              'Guardian: ${guardian.isEmpty ? notRecorded : guardian}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                guardian.isEmpty ? notRecorded : guardian,
                style: text.bodyLarge,
              ),
              Text(
                'Guardian',
                style: text.bodySmall?.copyWith(color: AppColors.navyMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (phone.isEmpty)
          number
        else if (_stacks(context)) ...[
          number,
          const SizedBox(height: 8),
          Align(alignment: AlignmentDirectional.centerEnd, child: copy),
        ] else
          Row(
            children: [
              Expanded(child: number),
              const SizedBox(width: 8),
              copy,
            ],
          ),
      ],
    );
  }
}

/// An icon and [child], read by screen readers as [semanticsLabel].
class _ContactLine extends StatelessWidget {
  const _ContactLine({
    required this.icon,
    required this.semanticsLabel,
    required this.child,
  });

  final IconData icon;
  final String semanticsLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: semanticsLabel,
    excludeSemantics: true,
    child: Row(
      children: [
        Icon(icon, color: AppColors.navyMuted),
        const SizedBox(width: 16),
        Expanded(child: child),
      ],
    ),
  );
}

/// The month shown, between buttons to the previous and next one; a button
/// is off when its callback is null.
class _MonthSwitcher extends StatelessWidget {
  const _MonthSwitcher({
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Previous month',
        color: AppColors.navy,
        onPressed: onPrevious,
        icon: const Icon(Icons.chevron_left_rounded),
      ),
      Flexible(
        // Read out again when the month changes.
        child: Semantics(
          container: true,
          liveRegion: true,
          child: Text(
            DateFormats.monthYear(month),
            key: const Key('student-month'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
      ),
      IconButton(
        tooltip: 'Next month',
        color: AppColors.navy,
        onPressed: onNext,
        icon: const Icon(Icons.chevron_right_rounded),
      ),
    ],
  );
}

/// How many days the student was present, late and absent, and their
/// attendance rate: late counts as attended, as in the monthly report.
class _MonthCounts extends StatelessWidget {
  const _MonthCounts({required this.days});

  final List<_Day> days;

  int _count(AttendanceStatus status) =>
      days.where((day) => day.status == status).length;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tiles = [
      for (final status in const [
        AttendanceStatus.present,
        AttendanceStatus.late,
        AttendanceStatus.absent,
      ])
        _CountTile(status: status, count: _count(status)),
    ];
    final total = days.length;
    final attended = total - _count(AttendanceStatus.absent);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_stacks(context))
          for (final (i, tile) in tiles.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            tile,
          ]
        else
          Row(
            children: [
              for (final (i, tile) in tiles.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: tile),
              ],
            ],
          ),
        if (total > 0) ...[
          const SizedBox(height: 12),
          Semantics(
            container: true,
            child: Text.rich(
              key: const Key('attendance-rate'),
              TextSpan(
                style: text.bodySmall?.copyWith(color: AppColors.navyMuted),
                children: [
                  const TextSpan(text: 'Attendance rate '),
                  TextSpan(
                    text: '${(attended * 100 / total).round()}%',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(
                    text: ' · $total school ${total == 1 ? 'day' : 'days'}',
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// e.g. "18" over "Present", read as "Present: 18".
class _CountTile extends StatelessWidget {
  _CountTile({required this.status, required this.count})
    : super(key: Key('count-${status.name}'));

  final AttendanceStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: '${status.label}: $count',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        decoration: BoxDecoration(
          color: status.tint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: text.titleLarge?.copyWith(color: status.color),
            ),
            Text(
              status.label,
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: status.color),
            ),
          ],
        ),
      ),
    );
  }
}

/// A school day and the student's mark, the mark under the date when they
/// do not fit side by side.
class _DayRow extends StatelessWidget {
  const _DayRow({required this.day});

  final _Day day;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Text(
            DateFormats.weekdayDayMonth(day.date),
            semanticsLabel: DateFormats.long(day.date),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          _Tag.status(day.status),
        ],
      ),
    ),
  );
}
