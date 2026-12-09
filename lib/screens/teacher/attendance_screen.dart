import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/date_format.dart';
import '../../core/theme.dart';
import '../../models/attendance_register.dart';
import '../../models/attendance_status.dart';
import '../../models/school_class.dart';
import '../../models/student.dart';
import '../../services/attendance_service.dart';
import '../../services/class_service.dart';
import '../../services/record_write_service.dart';
import '../../state/user_profile_controller.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/form_error_banner.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/search_picker.dart';
import '../../widgets/section_app_bar.dart';

/// Teacher's daily attendance register (FR-03), matching the class detail
/// layout: summary count cards, status filter, tappable student marks, and a
/// sticky submission bar.
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  StreamSubscription<List<SchoolClass>>? _classesSub;
  StreamSubscription<List<Student>>? _studentsSub;
  StreamSubscription<AttendanceRegister?>? _registerSub;

  List<SchoolClass>? _allClasses;
  Object? _classesError;

  String? _selectedClassId;
  bool _pendingSelectionSync = false;
  late DateTime _selectedDate;

  List<Student>? _students;
  Object? _studentsError;

  AttendanceRegister? _register;
  bool _registerLoaded = false;
  Object? _registerError;

  /// Marks edited by the teacher; seeded from [_register] or defaulted to
  /// [AttendanceStatus.present] for a fresh register.
  Map<String, AttendanceStatus> _draftMarks = {};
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
    _classesSub = context.read<ClassService>().watchClasses().listen(
      (classes) {
        if (!mounted) return;
        setState(() {
          _allClasses = classes;
        });
      },
      onError: (Object error) {
        debugPrint('Could not load classes: $error');
        if (mounted) setState(() => _classesError = error);
      },
    );
  }

  void _scheduleSyncSelection(List<SchoolClass> assigned) {
    final targetId = assigned.isEmpty
        ? null
        : assigned.any((c) => c.id == _selectedClassId)
        ? _selectedClassId
        : assigned.first.id;
    if (targetId == _selectedClassId || _pendingSelectionSync) return;
    _pendingSelectionSync = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendingSelectionSync = false;
      if (!mounted) return;
      setState(() {
        _selectedClassId = targetId;
        _filter = null;
        _watchClassData();
      });
    });
  }

  void _watchClassData() {
    _studentsSub?.cancel();
    _registerSub?.cancel();
    _students = null;
    _studentsError = null;
    _register = null;
    _registerLoaded = false;
    _registerError = null;
    _draftMarks = {};
    _dirty = false;
    _submitError = null;

    final classId = _selectedClassId;
    if (classId == null) return;

    _studentsSub = context
        .read<ClassService>()
        .watchStudents(classId)
        .listen(
          (students) {
            if (!mounted) return;
            setState(() {
              _students = students;
              _seedDraftMarks();
            });
          },
          onError: (Object error) {
            debugPrint('Could not load students: $error');
            if (mounted) setState(() => _studentsError = error);
          },
        );

    final registerId = AttendanceRegister.idFor(classId, _selectedDate);
    _registerSub = context
        .read<AttendanceService>()
        .watchRegister(registerId)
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

  void _seedDraftMarks() {
    final students = _students;
    if (students == null) return;
    final active = [
      for (final s in students)
        if (s.status == StudentStatus.active) s,
    ];
    final existing = _register?.entries ?? const <String, AttendanceStatus>{};
    _draftMarks = {
      for (final s in active) s.id: existing[s.id] ?? AttendanceStatus.present,
    };
  }

  Future<void> _pickClass(List<SchoolClass> assigned) async {
    final chosen = await SearchPickerPage.open<String>(
      Navigator.of(context),
      title: 'Choose a class',
      searchLabel: 'Search classes',
      emptyMessage: 'No classes assigned to you yet.',
      selected: _selectedClassId,
      options: [
        for (final c in assigned)
          PickerOption(
            value: c.id,
            title: c.name,
            subtitle: 'Class ID: ${c.id}',
          ),
      ],
    );
    if (chosen == null || chosen == _selectedClassId || !mounted) return;
    setState(() {
      _selectedClassId = chosen;
      _filter = null;
      _watchClassData();
    });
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
      _watchClassData();
    });
  }

  void _cycleMark(String studentId) {
    final current = _draftMarks[studentId] ?? AttendanceStatus.present;
    final next = switch (current) {
      AttendanceStatus.present => AttendanceStatus.absent,
      AttendanceStatus.absent => AttendanceStatus.late,
      AttendanceStatus.late => AttendanceStatus.present,
    };
    setState(() {
      _draftMarks = {..._draftMarks, studentId: next};
      _dirty = true;
      _submitError = null;
    });
  }

  void _markAllPresent() {
    setState(() {
      _draftMarks = {
        for (final id in _draftMarks.keys) id: AttendanceStatus.present,
      };
      _dirty = true;
      _submitError = null;
    });
  }

  Future<void> _submit(SchoolClass schoolClass, String teacherUid) async {
    setState(() {
      _saving = true;
      _submitError = null;
    });
    try {
      final wasSubmitted = _register != null;
      await RecordWriteService.submitRegister(
        attendanceService: context.read<AttendanceService>(),
        classId: schoolClass.id,
        className: schoolClass.name,
        date: _selectedDate,
        teacherId: teacherUid,
        entries: _draftMarks,
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            wasSubmitted
                ? 'Attendance updated for ${schoolClass.name}.'
                : 'Attendance submitted for ${schoolClass.name}.',
          ),
        ),
      );
    } on StateError catch (error) {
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

  @override
  Widget build(BuildContext context) {
    final profileController = context.watch<UserProfileController>();
    return Column(
      children: [
        const SectionAppBar(title: 'Attendance'),
        Expanded(child: _buildBody(profileController)),
      ],
    );
  }

  Widget _buildBody(UserProfileController profileController) {
    if (profileController.status == ProfileStatus.loading ||
        (_allClasses == null && _classesError == null)) {
      return const LoadingIndicator(label: 'Loading attendance');
    }
    if (profileController.status == ProfileStatus.error) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        child: LoadError(
          message: 'Couldn’t load your teacher profile.',
          onRetry: profileController.retry,
        ),
      );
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

    final classIds = profileController.profile?.classIds ?? const <String>[];
    var assigned = [
      for (final c in _allClasses!)
        if (classIds.contains(c.id)) c,
    ];
    _scheduleSyncSelection(assigned);

    if (assigned.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.screen),
        child: EmptyMessage(
          icon: Icons.info_outline_rounded,
          message: 'You are not assigned to a class yet. Ask an admin to assign your class first.',
        ),
      );
    }

    final selectedIndex = assigned.indexWhere((c) => c.id == _selectedClassId);
    if (selectedIndex < 0) {
      return const LoadingIndicator(label: 'Loading class register');
    }
    final schoolClass = assigned[selectedIndex];

    if (_studentsError != null || _registerError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        child: LoadError(
          message: 'Couldn’t load attendance for ${schoolClass.name}.',
          onRetry: () => setState(_watchClassData),
        ),
      );
    }

    if (_students == null || !_registerLoaded) {
      return const LoadingIndicator(label: 'Loading class register');
    }

    final activeStudents = [
      for (final s in _students!)
        if (s.status == StudentStatus.active) s,
    ];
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
        if (_filter == null ||
            (_draftMarks[s.id] ?? AttendanceStatus.present) == _filter)
          s,
    ];

    final unchangedExisting =
        register != null && mapEquals(_draftMarks, register.entries);
    final canSubmit =
        editable && !unchangedExisting && activeStudents.isNotEmpty;

    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const Key('daily-attendance-scroll'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              4,
              AppSpacing.screen,
              AppSpacing.section,
            ),
            children: [
              _HeaderSection(
                schoolClass: schoolClass,
                assignedClasses: assigned,
                selectedDate: _selectedDate,
                onPickClass: () => _pickClass(assigned),
                onPickDate: _pickDate,
              ),
              const SizedBox(height: AppSpacing.section),
              if (isProcessed) ...[
                const _StatusNoteCard(
                  icon: Icons.lock_outline_rounded,
                  text: 'Processed by admin — this register is locked and cannot be edited.',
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
                decoration: const InputDecoration(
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
                showMarkAll:
                    editable &&
                    _draftMarks.values.any(
                      (m) => m != AttendanceStatus.present,
                    ),
                onMarkAllPresent: _markAllPresent,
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
                    status: _draftMarks[student.id] ?? AttendanceStatus.present,
                    editable: editable,
                    onTap: () => _cycleMark(student.id),
                  ),
                  if (i < filteredStudents.length - 1) const Divider(),
                ],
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
          totalStudents: activeStudents.length,
          isProcessed: isProcessed,
          saving: _saving,
          onPressed: canSubmit
              ? () => _submit(schoolClass, profileController.uid)
              : null,
        ),
      ],
    );
  }
}

class _HeaderSection extends StatelessWidget {
  const _HeaderSection({
    required this.schoolClass,
    required this.assignedClasses,
    required this.selectedDate,
    required this.onPickClass,
    required this.onPickDate,
  });

  final SchoolClass schoolClass;
  final List<SchoolClass> assignedClasses;
  final DateTime selectedDate;
  final VoidCallback onPickClass;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (assignedClasses.length > 1) ...[
          PickerField(
            key: const Key('teacher-class-picker'),
            label: 'Class',
            hint: 'Choose a class…',
            value: schoolClass.name,
            onTap: onPickClass,
          ),
          const SizedBox(height: 12),
        ],
        Semantics(
          header: true,
          child: Text(schoolClass.name, style: text.headlineSmall),
        ),
        const SizedBox(height: 2),
        Text(
          DateFormats.long(selectedDate),
          style: text.bodyLarge?.copyWith(color: AppColors.navyMuted),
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
            side: const BorderSide(color: AppColors.fieldBorder),
            shape: const StadiumBorder(),
            minimumSize: const Size(48, 42),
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
    required this.showMarkAll,
    required this.onMarkAllPresent,
  });

  final String label;
  final int count;
  final bool showMarkAll;
  final VoidCallback onMarkAllPresent;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              header: true,
              child: Text(
                '$label ($count)',
                style: text.titleSmall?.copyWith(color: AppColors.navy),
              ),
            ),
          ),
          if (showMarkAll)
            TextButton(
              onPressed: onMarkAllPresent,
              child: const Text('Mark all present'),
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
    required this.editable,
    required this.onTap,
  });

  final Student student;
  final AttendanceStatus status;
  final bool editable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: editable,
    label: editable
        ? '${student.name}, ${status.label}. Tap to change mark.'
        : '${student.name}, ${status.label}',
    onTap: editable ? onTap : null,
    excludeSemantics: true,
    child: InkWell(
      onTap: editable ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  student.name,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
              const SizedBox(width: 12),
              AttendanceStatusLabel(status: status),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AttendanceFooter extends StatelessWidget {
  const _AttendanceFooter({
    required this.register,
    required this.totalStudents,
    required this.isProcessed,
    required this.saving,
    required this.onPressed,
  });

  final AttendanceRegister? register;
  final int totalStudents;
  final bool isProcessed;
  final bool saving;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final submittedAt = register?.submittedAt;
    final statusText = isProcessed
        ? 'Processed and locked by admin'
        : submittedAt != null
        ? 'Submitted ${DateFormats.time(submittedAt)}'
        : '$totalStudents students ready to submit';

    return Container(
      decoration: const BoxDecoration(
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
            child: Text(
              statusText,
              style: text.bodySmall?.copyWith(color: AppColors.navyMuted),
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
