import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme.dart';
import '../../../models/school_class.dart';
import '../../../models/student.dart';
import '../../../services/attendance_service.dart';
import '../../../services/class_service.dart';
import '../../../services/record_write_service.dart';
import '../../../widgets/attendance_widgets.dart';
import '../../../widgets/form_error_banner.dart';
import '../../../widgets/gradient_button.dart';
import '../../../widgets/search_picker.dart';
import '../../../widgets/section_app_bar.dart';

/// Transfers a student and (optionally) today's unprocessed attendance mark
/// from one class to another (FR-09), following the Teacher Assignment form
/// pattern.
class TransferStudentScreen extends StatefulWidget {
  const TransferStudentScreen({
    super.key,
    this.initialClassId,
    this.initialStudentId,
  });

  final String? initialClassId;
  final String? initialStudentId;

  /// Opens the screen on [navigator].
  static Future<void> open(
    NavigatorState navigator, {
    String? initialClassId,
    String? initialStudentId,
  }) => navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => TransferStudentScreen(
        initialClassId: initialClassId,
        initialStudentId: initialStudentId,
      ),
    ),
  );

  @override
  State<TransferStudentScreen> createState() => _TransferStudentScreenState();
}

class _TransferStudentScreenState extends State<TransferStudentScreen> {
  StreamSubscription<List<SchoolClass>>? _classesSub;
  StreamSubscription<List<Student>>? _studentsSub;

  List<SchoolClass>? _classes;
  Object? _classesError;

  String? _fromClassId;
  String? _studentId;
  String? _toClassId;

  List<Student>? _students;
  Object? _studentsError;

  bool _moveTodayAttendance = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fromClassId = widget.initialClassId;
    _studentId = widget.initialStudentId;
    _watchClasses();
    if (_fromClassId != null) _watchStudents(_fromClassId!);
  }

  @override
  void dispose() {
    _classesSub?.cancel();
    _studentsSub?.cancel();
    super.dispose();
  }

  void _watchClasses() {
    _classesSub?.cancel();
    _classesError = null;
    _classesSub = context.read<ClassService>().watchClasses().listen(
      (list) {
        if (mounted) setState(() => _classes = list);
      },
      onError: (Object error) {
        debugPrint('Could not load classes: $error');
        if (mounted) setState(() => _classesError = error);
      },
    );
  }

  void _watchStudents(String classId) {
    _studentsSub?.cancel();
    _students = null;
    _studentsError = null;
    _studentsSub = context
        .read<ClassService>()
        .watchStudents(classId)
        .listen(
          (list) {
            if (mounted) setState(() => _students = list);
          },
          onError: (Object error) {
            debugPrint('Could not load students: $error');
            if (mounted) setState(() => _studentsError = error);
          },
        );
  }

  SchoolClass? _classById(String? id) {
    final classes = _classes;
    if (id == null || classes == null) return null;
    for (final c in classes) {
      if (c.id == id) return c;
    }
    return null;
  }

  Student? get _student {
    final students = _students;
    if (_studentId == null || students == null) return null;
    for (final s in students) {
      if (s.id == _studentId && s.status == StudentStatus.active) return s;
    }
    return null;
  }

  String? get _validationNote {
    final from = _classById(_fromClassId);
    final to = _classById(_toClassId);
    if (from != null && to != null && from.id == to.id) {
      return '${to.name} is already the student’s current class.';
    }
    return null;
  }

  bool get _canTransfer =>
      !_saving &&
      _classById(_fromClassId) != null &&
      _student != null &&
      _classById(_toClassId) != null &&
      _fromClassId != _toClassId;

  Future<void> _pickFromClass() async {
    final list = _classes ?? const <SchoolClass>[];
    final id = await SearchPickerPage.open<String>(
      Navigator.of(context),
      title: 'Choose current class',
      searchLabel: 'Search classes',
      emptyMessage: 'No classes yet.',
      selected: _fromClassId,
      options: [
        for (final c in list)
          PickerOption(
            value: c.id,
            title: c.name,
            subtitle: c.isAssigned ? 'Assigned' : 'No class teacher',
          ),
      ],
    );
    if (id == null || id == _fromClassId || !mounted) return;
    setState(() {
      _fromClassId = id;
      _studentId = null;
      _error = null;
      _watchStudents(id);
    });
  }

  Future<void> _pickStudent() async {
    final active = [
      for (final s in _students ?? const <Student>[])
        if (s.status == StudentStatus.active) s,
    ];
    final id = await SearchPickerPage.open<String>(
      Navigator.of(context),
      title: 'Choose a student',
      searchLabel: 'Search students',
      emptyMessage: 'No active students in this class.',
      selected: _studentId,
      options: [
        for (final s in active)
          PickerOption(
            value: s.id,
            title: s.name,
            subtitle: s.guardianName.isEmpty
                ? 'Active student'
                : 'Guardian: ${s.guardianName}',
          ),
      ],
    );
    if (id != null && mounted) {
      setState(() {
        _studentId = id;
        _error = null;
      });
    }
  }

  Future<void> _pickToClass() async {
    final list = _classes ?? const <SchoolClass>[];
    final id = await SearchPickerPage.open<String>(
      Navigator.of(context),
      title: 'Choose destination class',
      searchLabel: 'Search classes',
      emptyMessage: 'No classes yet.',
      selected: _toClassId,
      options: [
        for (final c in list)
          PickerOption(
            value: c.id,
            title: c.name,
            subtitle: c.id == _fromClassId
                ? 'Current class'
                : 'Transfer target',
          ),
      ],
    );
    if (id != null && mounted) {
      setState(() {
        _toClassId = id;
        _error = null;
      });
    }
  }

  /// Extracts the year number from a class name (e.g. "4 Cerdik" -> 4).
  int? _yearOf(SchoolClass schoolClass) {
    final match = RegExp(r'\d+').firstMatch(schoolClass.name);
    return match == null ? null : int.tryParse(match.group(0)!);
  }

  Future<void> _transfer() async {
    final fromClass = _classById(_fromClassId);
    final toClass = _classById(_toClassId);
    final student = _student;
    if (fromClass == null || toClass == null || student == null) return;

    final fromYear = _yearOf(fromClass);
    final toYear = _yearOf(toClass);
    final isDifferentYear =
        fromYear != null && toYear != null && fromYear != toYear;

    if (isDifferentYear) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Transfer student to this class?'),
          content: Text(
            'Transfer ${student.name} from ${fromClass.name} to ${toClass.name}?'
            '${_moveTodayAttendance ? '\n\nIf both classes’ registers for today are submitted and not processed yet, their mark will move with them.' : ''}',
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: AppColors.onBlue,
              ),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.blue),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Transfer'),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('It’s a different year, confirm transfer?'),
          content: Text(
            '${student.name} is moving from Year $fromYear (${fromClass.name}) to Year $toYear (${toClass.name}).',
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: AppColors.onBlue,
              ),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.blue),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final movedEntry = await RecordWriteService.transferStudent(
        classService: context.read<ClassService>(),
        attendanceService: context.read<AttendanceService>(),
        student: student,
        toClass: toClass,
        moveTodayAttendance: _moveTodayAttendance,
        date: DateTime.now(),
      );

      if (!mounted) return;
      setState(() {
        _saving = false;
        _studentId = null;
        _toClassId = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            movedEntry
                ? '${student.name} and today’s mark transferred to ${toClass.name}.'
                : '${student.name} transferred to ${toClass.name}.',
          ),
        ),
      );
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } catch (error) {
      debugPrint('Could not transfer student: $error');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Couldn’t transfer student. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Transfer Student Record'),
    body: _classesError != null
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            child: LoadError(
              message: 'Couldn’t load classes.',
              onRetry: () => setState(_watchClasses),
            ),
          )
        : _classes == null
        ? const LoadingIndicator(label: 'Loading classes')
        : _form(),
  );

  Widget _form() {
    final text = Theme.of(context).textTheme;
    final fromClass = _classById(_fromClassId);
    final student = _student;
    final toClass = _classById(_toClassId);
    final note = _validationNote;
    const gap = SizedBox(height: AppSpacing.section);

    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const Key('transfer-scroll'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              8,
              AppSpacing.screen,
              AppSpacing.section,
            ),
            children: [
              Semantics(
                header: true,
                child: Text('Transfer student', style: text.headlineSmall),
              ),
              gap,
              PickerField(
                key: const Key('transfer-from-class'),
                label: 'From Class',
                hint: 'Type in a class name or choose…',
                value: fromClass?.name,
                onTap: _saving ? null : _pickFromClass,
              ),
              gap,
              if (_studentsError != null)
                LoadError(
                  message: 'Couldn’t load students.',
                  onRetry: () {
                    if (_fromClassId != null) {
                      setState(() => _watchStudents(_fromClassId!));
                    }
                  },
                )
              else
                PickerField(
                  key: const Key('transfer-student'),
                  label: 'Student',
                  hint: fromClass == null
                      ? 'Choose a current class first…'
                      : _students == null
                      ? 'Loading students…'
                      : 'Type in a student’s name or choose…',
                  value: student?.name,
                  detail: student != null && student.guardianName.isNotEmpty
                      ? 'Guardian: ${student.guardianName}'
                      : null,
                  onTap: _saving || fromClass == null || _students == null
                      ? null
                      : _pickStudent,
                ),
              gap,
              PickerField(
                key: const Key('transfer-to-class'),
                label: 'To Class',
                hint: 'Type in a class name or choose…',
                value: toClass?.name,
                onTap: _saving ? null : _pickToClass,
              ),
              gap,
              Card(
                child: SwitchListTile.adaptive(
                  key: const Key('transfer-move-today'),
                  value: _moveTodayAttendance,
                  onChanged: _saving
                      ? null
                      : (v) => setState(() => _moveTodayAttendance = v),
                  title: Text(
                    'Move today’s attendance mark',
                    style: text.titleSmall?.copyWith(color: AppColors.navy),
                  ),
                  subtitle: Text(
                    'Applies if both classes have submitted today’s register and neither is processed yet; otherwise the mark stays in the original class. Past processed registers stay archived in the original class.',
                    style: text.bodySmall?.copyWith(color: AppColors.navyMuted),
                  ),
                ),
              ),
              if (note != null) ...[
                gap,
                EmptyMessage(
                  key: const Key('transfer-note'),
                  icon: Icons.info_outline_rounded,
                  message: note,
                ),
              ],
              if (_error != null) ...[gap, FormErrorBanner(message: _error!)],
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.divider)),
          ),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            12,
            AppSpacing.screen,
            16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.history_edu_rounded,
                    size: 20,
                    color: AppColors.navyMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Historical processed registers remain preserved under the original class.',
                      style: text.bodySmall?.copyWith(
                        color: AppColors.navyMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GradientButton(
                buttonKey: const Key('transfer-submit'),
                label: 'Transfer',
                busy: _saving,
                busyLabel: 'Transferring student',
                onPressed: _canTransfer ? _transfer : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
