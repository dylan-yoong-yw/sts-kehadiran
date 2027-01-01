import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/date_format.dart';
import '../../core/theme.dart';
import '../../models/attendance_register.dart';
import '../../models/attendance_status.dart';
import '../../models/absent_student.dart';
import '../../models/school_class.dart';
import '../../models/student.dart';
import '../../services/my_classes_service.dart';
import '../../services/register_service.dart';
import '../../services/save_result.dart';
import '../../services/student_service.dart';
import '../../services/teacher_exceptions.dart';
import '../../state/user_profile_controller.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/class_dropdown.dart';
import '../../widgets/copyable_phone_text.dart';
import '../../widgets/form_error_banner.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/section_app_bar.dart';
import 'monthly_summary_screen.dart';

/// Teacher's daily attendance register (FR-03): class/date selection, summary
/// counts, status filter, tappable student marks, and register submission.
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  StreamSubscription<List<SchoolClass>>? _classesSub;
  StreamSubscription<List<Student>>? _studentsSub;
  StreamSubscription<AttendanceRegister?>? _registerSub;

  List<SchoolClass>? _classes;
  Object? _classesError;

  String? _selectedClassId;
  late DateTime _selectedDate;

  /// The class's students. Includes archived ones, who are not listed but
  /// may be named as absent in a register from before they left.
  List<Student>? _students;
  Object? _studentsError;

  AttendanceRegister? _register;
  bool _registerLoaded = false;
  Object? _registerError;

  /// Marks edited by the teacher; seeded from [_register] when loaded.
  Map<String, AttendanceStatus> _draftMarks = {};
  Set<String> _missingStudentIds = {};
  bool _dirty = false;
  bool _saving = false;
  String? _submitError;

  /// Null shows all students; otherwise filters by that mark.
  AttendanceStatus? _filter;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _watchClasses();
  }

  @override
  void dispose() {
    _classesSub?.cancel();
    _studentsSub?.cancel();
    _registerSub?.cancel();
    super.dispose();
  }

  void _watchClasses() {
    _classesSub?.cancel();
    _classesError = null;
    _classesSub = context.read<MyClassesService>().watchMyClasses().listen(
      (classes) {
        if (!mounted) return;
        final targetId = classes.isEmpty
            ? null
            : classes.any((c) => c.id == _selectedClassId)
            ? _selectedClassId
            : classes.first.id;
        final selectionChanged = targetId != _selectedClassId;
        setState(() {
          _classes = classes;
          _selectedClassId = targetId;
          if (selectionChanged) _filter = null;
        });
        if (selectionChanged) _watchClassData();
      },
      onError: (Object error) {
        debugPrint('Could not load classes: $error');
        if (mounted) setState(() => _classesError = error);
      },
    );
  }

  void _watchClassData() {
    _studentsSub?.cancel();
    _registerSub?.cancel();
    setState(() {
      _students = null;
      _studentsError = null;
      _register = null;
      _registerLoaded = false;
      _registerError = null;
      _draftMarks = {};
      _missingStudentIds = {};
      _dirty = false;
      _submitError = null;
    });

    final classId = _selectedClassId;
    if (classId == null) return;

    _studentsSub = context
        .read<StudentService>()
        .watchStudents(classId, includeArchived: true)
        .listen(
          (students) {
            if (!mounted) return;
            setState(() {
              _students = students;
              if (!_dirty) _seedDraftMarks();
            });
          },
          onError: (Object error) {
            debugPrint('Could not load students: $error');
            if (mounted) setState(() => _studentsError = error);
          },
        );

    _registerSub = context
        .read<RegisterService>()
        .watchRegister(classId, _selectedDate)
        .listen(
          (register) {
            if (!mounted) return;
            setState(() {
              _register = register;
              _registerLoaded = true;
              if (!_dirty) _seedDraftMarks();
            });
          },
          onError: (Object error) {
            debugPrint('Could not load register: $error');
            if (mounted) setState(() => _registerError = error);
          },
        );
  }

  List<Student> get _activeStudents => [
    for (final s in _students ?? const <Student>[])
      if (s.status == StudentStatus.active) s,
  ];

  /// The submitted marks of the students listed here. The register may also
  /// hold marks of students who have left the class since; submitting again
  /// keeps those ([RegisterService.submitRegister]).
  Map<String, AttendanceStatus> get _submittedMarks {
    final activeIds = {for (final s in _activeStudents) s.id};
    final existing = _register?.entries ?? const <String, AttendanceStatus>{};
    return {
      for (final entry in existing.entries)
        if (activeIds.contains(entry.key)) entry.key: entry.value,
    };
  }

  void _seedDraftMarks() {
    if (_students == null) return;
    _draftMarks = _submittedMarks;
    _missingStudentIds = {};
  }

  void _selectClass(String chosen) {
    if (chosen == _selectedClassId) return;
    setState(() {
      _selectedClassId = chosen;
      _filter = null;
    });
    _watchClassData();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(today.year - 1),
      lastDate: today,
    );
    if (picked == null || !mounted) return;
    final normalized = DateTime(picked.year, picked.month, picked.day);
    if (normalized == _selectedDate) return;
    setState(() {
      _selectedDate = normalized;
    });
    _watchClassData();
  }

  void _cycleMark(String studentId) {
    final current = _draftMarks[studentId];
    final next = switch (current) {
      null => AttendanceStatus.present,
      AttendanceStatus.present => AttendanceStatus.absent,
      AttendanceStatus.absent => AttendanceStatus.late,
      AttendanceStatus.late => AttendanceStatus.present,
    };
    setState(() {
      _draftMarks = {..._draftMarks, studentId: next};
      _missingStudentIds = {..._missingStudentIds}..remove(studentId);
      _dirty = true;
      _submitError = null;
    });
  }

  void _markRemainingPresent() {
    final active = _activeStudents;
    setState(() {
      final updated = Map<String, AttendanceStatus>.from(_draftMarks);
      for (final student in active) {
        updated.putIfAbsent(student.id, () => AttendanceStatus.present);
      }
      _draftMarks = updated;
      _missingStudentIds = {};
      _dirty = true;
      _submitError = null;
    });
  }

  Future<void> _submit(SchoolClass schoolClass) async {
    setState(() {
      _saving = true;
      _submitError = null;
      _missingStudentIds = {};
    });
    try {
      final result = await context.read<RegisterService>().submitRegister(
        schoolClass.id,
        _selectedDate,
        _draftMarks,
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(switch (result) {
            SaveResult.sent => 'Sent',
            SaveResult.queued =>
              "Saved offline - will send when you're back online",
          }),
        ),
      );
    } on RegisterLockedException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = error.message;
      });
    } on RegisterValidationException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _missingStudentIds = error.missingStudentIds.toSet();
        _submitError = error.message;
      });
    } on TeacherDataException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = error.message;
      });
    } catch (error) {
      debugPrint('Could not submit attendance: $error');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError =
            'Couldn’t save attendance. Check your connection and try again.';
      });
    }
  }

  /// Opens the Monthly AI Summary for the chosen class (FR-AI-01).
  void _openMonthlySummary() {
    // Read here: the new page sits above the signed-in user's providers.
    final uid = context.read<UserProfileController>().uid;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MonthlySummaryScreen(uid: uid, initialClassId: _selectedClassId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SectionAppBar(
          title: 'Attendance',
          actions: [
            IconButton(
              tooltip: MonthlySummaryScreen.title,
              icon: const Icon(Icons.auto_awesome_rounded),
              onPressed: _openMonthlySummary,
            ),
          ],
        ),
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _buildBody() {
    if (_classes == null && _classesError == null) {
      return const LoadingIndicator(label: 'Loading attendance');
    }
    if (_classesError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        child: LoadError(
          message: 'Couldn’t load classes.',
          onRetry: () => setState(_watchClasses),
        ),
      );
    }

    final classes = _classes!;
    if (classes.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.screen),
        child: EmptyMessage(
          icon: Icons.info_outline_rounded,
          message: 'You are not assigned to a class yet. Ask an admin to assign your class first.',
        ),
      );
    }

    final selectedIndex = classes.indexWhere((c) => c.id == _selectedClassId);
    if (selectedIndex < 0) {
      return const LoadingIndicator(label: 'Loading class register');
    }
    final schoolClass = classes[selectedIndex];

    if (_studentsError != null || _registerError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        child: LoadError(
          message: 'Couldn’t load attendance for ${schoolClass.name}.',
          onRetry: _watchClassData,
        ),
      );
    }

    if (_students == null || !_registerLoaded) {
      return const LoadingIndicator(label: 'Loading class register');
    }

    final activeStudents = _activeStudents;
    final register = _register;
    final isProcessed = register?.isProcessed ?? false;
    final editable = !isProcessed && !_saving && activeStudents.isNotEmpty;

    final presentCount = _draftMarks.values
        .where((m) => m == AttendanceStatus.present)
        .length;
    final absentCount = _draftMarks.values
        .where((m) => m == AttendanceStatus.absent)
        .length;
    final lateCount = _draftMarks.values
        .where((m) => m == AttendanceStatus.late)
        .length;

    final filteredStudents = [
      for (final s in activeStudents)
        if (_filter == null || _draftMarks[s.id] == _filter) s,
    ];

    final hasUnmarked = activeStudents.any(
      (s) => !_draftMarks.containsKey(s.id),
    );
    final unchangedExisting =
        register != null && mapEquals(_draftMarks, _submittedMarks);
    final canSubmit =
        editable && !unchangedExisting && activeStudents.isNotEmpty;

    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const Key('daily-attendance-scroll'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              24,
              AppSpacing.screen,
              AppSpacing.section,
            ),
            children: [
              _HeaderSection(
                schoolClass: schoolClass,
                assignedClasses: classes,
                selectedDate: _selectedDate,
                onSelectClass: _selectClass,
                onPickDate: _pickDate,
              ),
              const SizedBox(height: AppSpacing.section),
              if (isProcessed) ...[
                _StatusNoteCard(
                  icon: Icons.lock_outline_rounded,
                  text: 'Processed by the office — this register is locked and cannot be edited.',
                  background: AppColors.processedSurface,
                  foreground: AppColors.processedText,
                ),
                const SizedBox(height: AppSpacing.section),
              ],
              _SummaryRow(
                present: presentCount,
                absent: absentCount,
                late: lateCount,
              ),
              const SizedBox(height: AppSpacing.section),
              DropdownButtonFormField<AttendanceStatus?>(
                key: ValueKey('attendance-filter-${schoolClass.id}'),
                initialValue: _filter,
                decoration: InputDecoration(
                  labelText: 'Show students',
                  fillColor: AppColors.surface,
                ),
                items: [
                  const DropdownMenuItem<AttendanceStatus?>(
                    value: null,
                    child: Text('All'),
                  ),
                  for (final status in AttendanceStatus.values)
                    DropdownMenuItem<AttendanceStatus?>(
                      value: status,
                      child: Text(status.label),
                    ),
                ],
                onChanged: (value) => setState(() => _filter = value),
              ),
              const SizedBox(height: AppSpacing.section),
              _ListControlsHeader(
                label: _filter == null ? 'All students' : _filter!.label,
                count: filteredStudents.length,
                showMarkRemaining: editable && hasUnmarked,
                onMarkRemainingPresent: _markRemainingPresent,
              ),
              if (activeStudents.isEmpty)
                const EmptyMessage(
                  icon: Icons.info_outline_rounded,
                  message: 'No active students in this class yet.',
                )
              else if (filteredStudents.isEmpty)
                EmptyMessage(
                  icon: Icons.check_circle_outline_rounded,
                  message: 'No ${_filter!.label.toLowerCase()} students.',
                )
              else ...[
                for (final (i, student) in filteredStudents.indexed) ...[
                  _StudentAttendanceRow(
                    key: Key('attendance-student-${student.id}'),
                    student: student,
                    status: _draftMarks[student.id],
                    missing: _missingStudentIds.contains(student.id),
                    editable: editable,
                    onTap: () => _cycleMark(student.id),
                  ),
                  if (i < filteredStudents.length - 1) const Divider(),
                ],
              ],
              if (register != null && !_dirty) ...[
                const SizedBox(height: AppSpacing.section),
                _AbsentStudentsSection(
                  students: [
                    for (final student in absentStudents(register, _students!))
                      if (student.mark == AttendanceStatus.absent ||
                          student.mark == AttendanceStatus.late)
                        student,
                  ],
                ),
              ],
              if (_submitError != null) ...[
                const SizedBox(height: AppSpacing.section),
                FormErrorBanner(message: _submitError!),
              ],
            ],
          ),
        ),
        _AttendanceFooter(
          register: register,
          markedCount: _draftMarks.length,
          totalStudents: activeStudents.length,
          isProcessed: isProcessed,
          saving: _saving,
          onPressed: canSubmit ? () => _submit(schoolClass) : null,
        ),
      ],
    );
  }
}

/// Follow-up contacts are shown from the submitted register, never from
/// unsaved attendance marks.
class _AbsentStudentsSection extends StatelessWidget {
  const _AbsentStudentsSection({required this.students});

  final List<AbsentStudent> students;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Absent students', style: text.titleMedium),
        const SizedBox(height: 8),
        if (students.isEmpty)
          const _AllPresentMessage()
        else
          for (final student in students)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.person_off_outlined),
                ),
                title: Text(student.name),
                subtitle: Text(
                  student.guardianPhone.isEmpty
                      ? 'Emergency contact not recorded'
                      : '${student.guardianName.isEmpty ? 'Parent / guardian' : student.guardianName} · ${student.guardianPhone}',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _showContact(context, student),
              ),
            ),
      ],
    );
  }

  Future<void> _showContact(BuildContext parentContext, AbsentStudent student) {
    var copied = false;
    return showModalBottomSheet<void>(
      context: parentContext,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Text(
                  student.guardianName.isEmpty
                      ? 'Parent / guardian'
                      : student.guardianName,
                ),
                const SizedBox(height: 4),
                if (student.guardianPhone.isEmpty)
                  const Text('Emergency phone not recorded')
                else
                  CopyablePhoneText(
                    phone: student.guardianPhone,
                    onCopied: () => setSheetState(() => copied = true),
                  ),
                if (copied) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Emergency phone copied.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.present),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AllPresentMessage extends StatelessWidget {
  const _AllPresentMessage();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.present.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
    ),
    child: const Row(
      children: [
        Icon(Icons.check_circle_outline_rounded),
        SizedBox(width: 12),
        Text('All present'),
      ],
    ),
  );
}

class _HeaderSection extends StatelessWidget {
  const _HeaderSection({
    required this.schoolClass,
    required this.assignedClasses,
    required this.selectedDate,
    required this.onSelectClass,
    required this.onPickDate,
  });

  final SchoolClass schoolClass;
  final List<SchoolClass> assignedClasses;
  final DateTime selectedDate;
  final ValueChanged<String> onSelectClass;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Only a teacher with more than one class has a class to choose;
        // the dropdown then names the class, so it is not repeated below.
        if (assignedClasses.length > 1) ...[
          ClassDropdown(
            key: const Key('teacher-class-picker'),
            classes: assignedClasses,
            selectedId: schoolClass.id,
            onChanged: onSelectClass,
          ),
          const SizedBox(height: 16),
        ] else ...[
          Semantics(
            header: true,
            child: Text(schoolClass.name, style: text.headlineSmall),
          ),
          const SizedBox(height: 2),
        ],
        // Its own node, so it is not read as part of the dropdown above.
        Semantics(
          container: true,
          header: true,
          child: Text(
            DateFormats.long(selectedDate),
            key: const Key('attendance-date'),
            style: text.titleMedium?.copyWith(color: AppColors.navy),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          key: const Key('attendance-change-date'),
          onPressed: onPickDate,
          icon: const Icon(Icons.calendar_today_rounded, size: 18),
          label: const Text('Change date'),
          style: OutlinedButton.styleFrom(
            backgroundColor: AppColors.surface,
            foregroundColor: AppColors.navy,
            side: BorderSide(color: AppColors.fieldBorder),
            shape: const StadiumBorder(),
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          ),
        ),
      ],
    );
  }
}

class _StatusNoteCard extends StatelessWidget {
  const _StatusNoteCard({
    required this.icon,
    required this.text,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Icon(icon, color: foreground),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: foreground),
          ),
        ),
      ],
    ),
  );
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.present,
    required this.absent,
    required this.late,
  });

  final int present;
  final int absent;
  final int late;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _CountCard(status: AttendanceStatus.present, count: present),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _CountCard(status: AttendanceStatus.absent, count: absent),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _CountCard(status: AttendanceStatus.late, count: late),
      ),
    ],
  );
}

class _CountCard extends StatelessWidget {
  const _CountCard({required this.status, required this.count});

  final AttendanceStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: '${status.label}: $count',
      excludeSemantics: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          child: Column(
            children: [
              Icon(status.icon, color: status.color, size: 24),
              const SizedBox(height: 6),
              Text(
                status.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall?.copyWith(color: AppColors.navy),
              ),
              const SizedBox(height: 2),
              Text(
                '$count',
                style: text.headlineSmall?.copyWith(color: status.color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ListControlsHeader extends StatelessWidget {
  const _ListControlsHeader({
    required this.label,
    required this.count,
    required this.showMarkRemaining,
    required this.onMarkRemainingPresent,
  });

  final String label;
  final int count;
  final bool showMarkRemaining;
  final VoidCallback onMarkRemainingPresent;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Semantics(
            container: true,
            header: true,
            child: Text(
              '$label ($count)',
              style: text.titleSmall?.copyWith(color: AppColors.navy),
            ),
          ),
          if (showMarkRemaining)
            TextButton(
              key: const Key('attendance-mark-remaining-present'),
              onPressed: onMarkRemainingPresent,
              child: const Text('Mark remaining present'),
            )
          else
            Text(
              'Tap to change',
              style: text.bodySmall?.copyWith(color: AppColors.navyMuted),
            ),
        ],
      ),
    );
  }
}

class _StudentAttendanceRow extends StatelessWidget {
  const _StudentAttendanceRow({
    super.key,
    required this.student,
    required this.status,
    required this.missing,
    required this.editable,
    required this.onTap,
  });

  final Student student;
  final AttendanceStatus? status;
  final bool missing;
  final bool editable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final statusLabel = status?.label ?? 'Unmarked';
    return Semantics(
      container: true,
      button: editable,
      label: editable
          ? '${student.name}, $statusLabel. Tap to change mark.'
          : '${student.name}, $statusLabel',
      onTap: editable ? onTap : null,
      excludeSemantics: true,
      child: InkWell(
        onTap: editable ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: missing
              ? BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                )
              : null,
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  student.name,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
              const SizedBox(width: 12),
              if (status != null)
                AttendanceStatusLabel(status: status!)
              else
                Text(
                  'Unmarked',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: missing ? AppColors.error : AppColors.navyMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttendanceFooter extends StatelessWidget {
  const _AttendanceFooter({
    required this.register,
    required this.markedCount,
    required this.totalStudents,
    required this.isProcessed,
    required this.saving,
    required this.onPressed,
  });

  final AttendanceRegister? register;
  final int markedCount;
  final int totalStudents;
  final bool isProcessed;
  final bool saving;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final submittedAt = register?.submittedAt;
    final statusText = isProcessed
        ? 'Processed by the office'
        : register != null
        ? (submittedAt != null
              ? 'Submitted ${DateFormats.time(submittedAt)}'
              : 'Waiting to send')
        : '$markedCount of $totalStudents marked';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screen,
        vertical: 12,
      ),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                statusText,
                style: text.bodyMedium?.copyWith(color: AppColors.navy),
              ),
            ),
          ),
          const SizedBox(width: 12),
          GradientButton(
            buttonKey: const Key('attendance-submit-button'),
            label: register == null ? 'Submit' : 'Update',
            busy: saving,
            busyLabel: 'Saving attendance',
            minimumSize: const Size(116, 48),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            onPressed: onPressed,
          ),
        ],
      ),
    );
  }
}
