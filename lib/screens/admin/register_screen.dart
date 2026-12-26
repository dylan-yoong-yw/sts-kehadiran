import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/date_format.dart';
import '../../core/theme.dart';
import '../../models/attendance_register.dart';
import '../../models/attendance_status.dart';
import '../../models/student.dart';
import '../../services/attendance_service.dart';
import '../../services/class_service.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/section_app_bar.dart';

/// Which students [RegisterScreen] lists.
enum RegisterFilter {
  absent('Absent', AttendanceStatus.absent),
  late('Late', AttendanceStatus.late),
  present('Present', AttendanceStatus.present),
  all('All', null);

  const RegisterFilter(this.label, this.status);

  final String label;

  /// The mark shown; null for every student.
  final AttendanceStatus? status;

  /// Heading above the list, e.g. "Absent students".
  String get heading => status == null ? 'All students' : '$label students';

  /// Shown when no student matches, e.g. "No absent students."
  String get empty => status == null
      ? 'No students in this register.'
      : 'No ${label.toLowerCase()} students.';
}

/// One class's register for one day (FR-08, design 9_attendanceAdmin3):
/// counts, the students by mark, and "Done" once the admin has keyed it
/// into the school system ("Undo" afterwards).
///
/// Starts from [register] as listed, then follows it live.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.register,
    required this.adminUid,
  });

  final AttendanceRegister register;

  /// The signed-in admin, recorded as `processedBy`.
  final String adminUid;

  /// Opens the register screen on [navigator].
  static Future<void> open(
    NavigatorState navigator, {
    required AttendanceRegister register,
    required String adminUid,
  }) => navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => RegisterScreen(register: register, adminUid: adminUid),
    ),
  );

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  late Stream<AttendanceRegister?> _register;
  late Stream<List<Student>> _students;
  RegisterFilter _filter = RegisterFilter.absent;

  /// While "Done" or "Undo" is being saved.
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _watchRegister();
    _watchStudents();
  }

  void _watchRegister() => _register = context
      .read<AttendanceService>()
      .watchRegister(widget.register.id);

  void _watchStudents() => _students = context
      .read<ClassService>()
      .watchStudents(widget.register.classId);

  Future<bool> _confirm({
    required String title,
    required String message,
    required String action,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _save(Future<void> Function(AttendanceService) write) async {
    final service = context.read<AttendanceService>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await write(service);
    } catch (error) {
      debugPrint('Could not update register: $error');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Couldn’t save. Check your connection and try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _markDone(AttendanceRegister register) async {
    final confirmed = await _confirm(
      title: 'Mark as processed?',
      message:
          'Confirm that ${register.className}’s register for '
          '${DateFormats.dayMonthYear(register.date)} has been keyed into '
          'the school system.',
      action: 'Done',
    );
    if (!confirmed || !mounted) return;
    await _save(
      (service) =>
          service.markProcessed(register.id, adminUid: widget.adminUid),
    );
  }

  Future<void> _undo(AttendanceRegister register) async {
    final confirmed = await _confirm(
      title: 'Undo processing?',
      message:
          '${register.className}’s register will be marked as not yet keyed '
          'into the school system.',
      action: 'Undo',
    );
    if (!confirmed || !mounted) return;
    await _save((service) => service.markUnprocessed(register.id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Attendance'),
    body: StreamBuilder<AttendanceRegister?>(
      // A new stream after a retry starts from a fresh snapshot.
      key: ObjectKey(_register),
      stream: _register,
      initialData: widget.register,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('Could not load register: ${snapshot.error}');
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.screen),
            child: LoadError(
              message: 'Couldn’t load this register.',
              onRetry: () => setState(_watchRegister),
            ),
          );
        }
        final register = snapshot.data;
        if (register == null) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.screen),
            child: EmptyMessage(
              icon: Icons.info_outline_rounded,
              message: 'This register is no longer available.',
            ),
          );
        }
        return Column(
          children: [
            Expanded(child: _details(register)),
            _Footer(
              register: register,
              saving: _saving,
              onDone: () => _markDone(register),
              onUndo: () => _undo(register),
            ),
          ],
        );
      },
    ),
  );

  Widget _details(AttendanceRegister register) {
    final text = Theme.of(context).textTheme;
    return ListView(
      key: const Key('register-scroll'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        8,
        AppSpacing.screen,
        AppSpacing.section,
      ),
      children: [
        Semantics(
          header: true,
          child: Text(register.className, style: text.headlineSmall),
        ),
        const SizedBox(height: 4),
        Text(
          DateFormats.long(register.date),
          style: text.bodyLarge?.copyWith(color: AppColors.navyMuted),
        ),
        const SizedBox(height: AppSpacing.section),
        _SummaryCards(register: register),
        const SizedBox(height: AppSpacing.section),
        DropdownButtonFormField<RegisterFilter>(
          key: const Key('register-filter'),
          initialValue: _filter,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Show students'),
          items: [
            for (final filter in RegisterFilter.values)
              DropdownMenuItem(value: filter, child: Text(filter.label)),
          ],
          onChanged: (filter) {
            if (filter != null) setState(() => _filter = filter);
          },
        ),
        const SizedBox(height: AppSpacing.section),
        StreamBuilder<List<Student>>(
          key: ObjectKey(_students),
          stream: _students,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              debugPrint('Could not load students: ${snapshot.error}');
              return LoadError(
                message: 'Couldn’t load the students’ names.',
                onRetry: () => setState(_watchStudents),
              );
            }
            final students = snapshot.data;
            if (students == null) {
              return const LoadingIndicator(label: 'Loading students');
            }
            return _StudentList(
              register: register,
              students: students,
              filter: _filter,
            );
          },
        ),
      ],
    );
  }
}

/// Present, Absent and Late counts: side by side, or stacked when large
/// text would not fit.
class _SummaryCards extends StatelessWidget {
  const _SummaryCards({required this.register});

  final AttendanceRegister register;

  static const _spacing = 12.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final marks = AttendanceStatus.values;
      final width =
          (constraints.maxWidth - _spacing * (marks.length - 1)) / marks.length;
      // A card must fit "Present" and its icon at the current text size.
      final side = width >= MediaQuery.textScalerOf(context).scale(96);
      final cards = [
        for (final mark in marks)
          _CountCard(status: mark, count: register.count(mark), compact: !side),
      ];
      if (side) {
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, card) in cards.indexed) ...[
                if (i > 0) const SizedBox(width: _spacing),
                Expanded(child: card),
              ],
            ],
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, card) in cards.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            card,
          ],
        ],
      );
    },
  );
}

class _CountCard extends StatelessWidget {
  const _CountCard({
    required this.status,
    required this.count,
    required this.compact,
  });

  final AttendanceStatus status;
  final int count;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final label = Text(status.label, style: text.titleSmall);
    final number = Text(
      '$count',
      style: text.headlineSmall?.copyWith(color: status.color),
    );
    final icon = Icon(status.icon, color: status.color);
    return Semantics(
      container: true,
      label: '${status.label}: $count',
      excludeSemantics: true,
      child: Card(
        key: Key('count-${status.name}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: compact
              ? Row(
                  children: [
                    icon,
                    const SizedBox(width: 12),
                    Expanded(child: label),
                    number,
                  ],
                )
              : Column(
                  children: [icon, const SizedBox(height: 4), label, number],
                ),
        ),
      ),
    );
  }
}

/// The register's students matching [filter], by name, each with their
/// mark. Students who are no longer in the class are looked up among all
/// students and shown as "[name] (transferred to [class])" (FR-09).
class _StudentList extends StatefulWidget {
  const _StudentList({
    required this.register,
    required this.students,
    required this.filter,
  });

  final AttendanceRegister register;

  /// The students now in the register's class.
  final List<Student> students;
  final RegisterFilter filter;

  @override
  State<_StudentList> createState() => _StudentListState();
}

class _StudentListState extends State<_StudentList> {
  /// The marked students who are not in the class, last looked up.
  Set<String> _lookedUp = const {};

  /// What to call them, by ID; null while they are being looked up. Those
  /// not found, or all of them if the lookup fails, are left out.
  Map<String, String>? _formerNames = const {};

  @override
  void initState() {
    super.initState();
    _lookUpFormer();
  }

  @override
  void didUpdateWidget(_StudentList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _lookUpFormer();
  }

  Future<void> _lookUpFormer() async {
    final inClass = {for (final s in widget.students) s.id};
    final ids = widget.register.entries.keys.toSet().difference(inClass);
    if (setEquals(ids, _lookedUp)) return;
    _lookedUp = ids;
    _formerNames = null;
    final names = <String, String>{};
    if (ids.isNotEmpty) {
      try {
        final found = await context.read<ClassService>().findStudents(ids);
        for (final (:student, :className) in found) {
          names[student.id] = className == null
              ? '${student.name} (transferred)'
              : '${student.name} (transferred to $className)';
        }
      } catch (error) {
        debugPrint('Could not look up transferred students: $error');
      }
    }
    // The register or class may have changed while waiting.
    if (!mounted || !identical(ids, _lookedUp)) return;
    setState(() => _formerNames = names);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final filter = widget.filter;
    final former = _formerNames;
    final names = {...?former, for (final s in widget.students) s.id: s.name};
    final notFound = former == null ? 'Loading name…' : 'Unknown student';
    final rows = [
      for (final MapEntry(key: id, value: mark)
          in widget.register.entries.entries)
        if (filter.status == null || filter.status == mark)
          (names[id] ?? notFound, mark),
    ]..sort((a, b) => a.$1.toLowerCase().compareTo(b.$1.toLowerCase()));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  '${filter.heading} (${rows.length})',
                  style: text.titleSmall,
                ),
              ),
            ),
            // Each row's mark is read with its name; the column title is
            // only visual.
            ExcludeSemantics(
              child: Text(
                'Remarks',
                style: text.bodySmall?.copyWith(color: AppColors.navyMuted),
              ),
            ),
          ],
        ),
        const Divider(height: 16),
        if (rows.isEmpty)
          EmptyMessage(icon: Icons.check_circle_outline, message: filter.empty)
        else
          for (final (name, mark) in rows) ...[
            _StudentRow(name: name, status: mark),
            const Divider(),
          ],
      ],
    );
  }
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({required this.name, required this.status});

  final String name;
  final AttendanceStatus status;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        // Wraps the mark onto its own line when large text needs the room.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(name, style: Theme.of(context).textTheme.bodyLarge),
            AttendanceStatusLabel(status: status),
          ],
        ),
      ),
    ),
  );
}

/// "Done" with its instruction, or, once processed, when it was processed
/// and "Undo".
class _Footer extends StatelessWidget {
  const _Footer({
    required this.register,
    required this.saving,
    required this.onDone,
    required this.onUndo,
  });

  final AttendanceRegister register;
  final bool saving;
  final VoidCallback onDone;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final processedAt = register.processedAt;
    final spinner = SizedBox.square(
      dimension: 20,
      child: CircularProgressIndicator(
        strokeWidth: 2.5,
        semanticsLabel: 'Saving',
        color: AppColors.navy,
      ),
    );

    final Widget message;
    final Widget button;
    if (register.isProcessed) {
      message = Row(
        children: [
          Icon(Icons.task_alt_rounded, color: AppColors.present),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              processedAt == null
                  // The server has not set its time yet.
                  ? 'Processed just now'
                  : 'Processed on ${DateFormats.short(processedAt)}, '
                        '${DateFormats.time(processedAt)}',
              key: const Key('processed-on'),
              style: text.bodyLarge,
            ),
          ),
        ],
      );
      button = OutlinedButton(
        key: const Key('register-undo'),
        onPressed: saving ? null : onUndo,
        child: saving ? spinner : const Text('Undo'),
      );
    } else {
      message = Text(
        'Click ‘Done’ once keyed into the school system',
        style: text.bodyLarge,
      );
      button = GradientButton(
        buttonKey: const Key('register-done'),
        label: 'Done',
        minimumSize: const Size(96, 48),
        busy: saving,
        busyLabel: 'Saving',
        onPressed: onDone,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screen,
          vertical: 12,
        ),
        child: Row(
          children: [
            Expanded(child: message),
            const SizedBox(width: 12),
            button,
          ],
        ),
      ),
    );
  }
}
