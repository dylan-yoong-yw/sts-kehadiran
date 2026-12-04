import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/school_class.dart';
import '../../models/teacher.dart';
import '../../services/class_service.dart';
import '../../services/teacher_service.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/search_picker.dart';
import '../../widgets/section_app_bar.dart';

/// What the admin wants to do with the chosen class.
enum AssignmentAction {
  assign('Assign as class teacher', 'Assign'),
  remove('Remove class teacher', 'Remove');

  const AssignmentAction(this.label, this.button);

  /// Shown in the Action picker.
  final String label;

  /// The save button's label.
  final String button;
}

/// Assigns or removes a class's class teacher (FR-01, design
/// 9_assignTeacherAdmin). Each class has at most one class teacher; a
/// teacher may have several classes.
class TeacherAssignmentScreen extends StatefulWidget {
  const TeacherAssignmentScreen({super.key});

  /// Opens the screen on [navigator].
  static Future<void> open(NavigatorState navigator) => navigator.push(
    MaterialPageRoute<void>(builder: (_) => const TeacherAssignmentScreen()),
  );

  @override
  State<TeacherAssignmentScreen> createState() =>
      _TeacherAssignmentScreenState();
}

class _TeacherAssignmentScreenState extends State<TeacherAssignmentScreen> {
  StreamSubscription<List<Teacher>>? _teachersSub;
  StreamSubscription<List<SchoolClass>>? _classesSub;
  List<Teacher>? _teachers;
  List<SchoolClass>? _classes;
  Object? _error;

  String? _teacherId;
  String? _classId;
  AssignmentAction? _action;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void dispose() {
    _teachersSub?.cancel();
    _classesSub?.cancel();
    super.dispose();
  }

  void _onError(Object error) {
    debugPrint('Could not load teachers or classes: $error');
    if (mounted) setState(() => _error = error);
  }

  void _listen() {
    _teachersSub?.cancel();
    _classesSub?.cancel();
    _teachers = null;
    _classes = null;
    _error = null;
    _teachersSub = context.read<TeacherService>().watchTeachers().listen(
      (teachers) => setState(() => _teachers = teachers),
      onError: _onError,
    );
    _classesSub = context.read<ClassService>().watchClasses().listen(
      (classes) => setState(() => _classes = classes),
      onError: _onError,
    );
  }

  // The chosen items, looked up in the latest lists so they stay current.
  Teacher? get _teacher =>
      _teachers?.where((t) => t.id == _teacherId).firstOrNull;
  SchoolClass? get _class =>
      _classes?.where((c) => c.id == _classId).firstOrNull;

  /// How a class's teacher is named; their uid is never shown.
  String _teacherName(String uid) =>
      _teachers?.where((t) => t.id == uid).firstOrNull?.displayName ??
      'a teacher who is no longer listed';

  /// The classes [teacher] is class teacher of, by name.
  String _classesOf(Teacher teacher) {
    final names = [
      for (final c in _classes ?? const <SchoolClass>[])
        if (c.teacherId == teacher.id) c.name,
    ];
    return names.isEmpty ? 'No classes' : names.join(', ');
  }

  String _classTeacherOf(SchoolClass schoolClass) {
    final uid = schoolClass.teacherId;
    return uid == null
        ? 'No class teacher'
        : 'Class teacher: ${_teacherName(uid)}';
  }

  /// Why the save button is disabled, or what saving will change; null
  /// when there is nothing to say yet.
  String? get _note {
    final teacher = _teacher, schoolClass = _class;
    if (schoolClass == null) return null;
    switch (_action) {
      case AssignmentAction.assign:
        if (teacher != null && schoolClass.teacherId == teacher.id) {
          return '${teacher.displayName} is already the class teacher of '
              '${schoolClass.name}.';
        }
      case AssignmentAction.remove:
        final uid = schoolClass.teacherId;
        return uid == null
            ? '${schoolClass.name} has no class teacher to remove.'
            : '${_teacherName(uid)} will no longer be the class teacher of '
                  '${schoolClass.name}.';
      case null:
    }
    return null;
  }

  bool get _canSave {
    final schoolClass = _class;
    if (_saving || schoolClass == null) return false;
    return switch (_action) {
      AssignmentAction.assign =>
        _teacher != null && schoolClass.teacherId != _teacherId,
      AssignmentAction.remove => schoolClass.teacherId != null,
      null => false,
    };
  }

  Future<void> _pickTeacher() async {
    final teachers = _teachers ?? const <Teacher>[];
    final id = await SearchPickerPage.open<String>(
      Navigator.of(context),
      title: 'Choose a teacher',
      searchLabel: 'Search teachers',
      emptyMessage: 'No teachers have signed up yet.',
      selected: _teacherId,
      options: [
        for (final teacher in teachers)
          PickerOption(
            value: teacher.id,
            title: teacher.displayName,
            subtitle: _classesOf(teacher),
          ),
      ],
    );
    if (id != null && mounted) setState(() => _teacherId = id);
  }

  Future<void> _pickClass() async {
    final classes = _classes ?? const <SchoolClass>[];
    final id = await SearchPickerPage.open<String>(
      Navigator.of(context),
      title: 'Choose a class',
      searchLabel: 'Search classes',
      emptyMessage: 'No classes yet.',
      selected: _classId,
      options: [
        for (final schoolClass in classes)
          PickerOption(
            value: schoolClass.id,
            title: schoolClass.name,
            subtitle: _classTeacherOf(schoolClass),
          ),
      ],
    );
    if (id != null && mounted) setState(() => _classId = id);
  }

  Future<void> _pickAction() async {
    final action = await showModalBottomSheet<AssignmentAction>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screen,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    'Choose an action',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (final action in AssignmentAction.values)
                ListTile(
                  key: Key('action-${action.name}'),
                  minTileHeight: 56,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screen,
                  ),
                  selected: action == _action,
                  selectedColor: AppColors.darkGreen,
                  title: Text(action.label),
                  trailing: action == _action
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(context, action),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (action != null && mounted) setState(() => _action = action);
  }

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

  Future<void> _save() async {
    final schoolClass = _class, teacher = _teacher, action = _action;
    if (schoolClass == null || action == null) return;
    final previous = schoolClass.teacherId;

    final bool confirmed;
    final String done;
    final Future<void> Function(TeacherService) write;
    switch (action) {
      case AssignmentAction.assign:
        if (teacher == null) return;
        confirmed = previous == null
            ? await _confirm(
                title: 'Assign class teacher?',
                message:
                    'Assign ${teacher.displayName} as class teacher of '
                    '${schoolClass.name}?',
                action: 'Assign',
              )
            : await _confirm(
                title: 'Replace class teacher?',
                message:
                    '${schoolClass.name} is currently assigned to '
                    '${_teacherName(previous)}. Replace with '
                    '${teacher.displayName}?',
                action: 'Replace',
              );
        done =
            '${teacher.displayName} is now the class teacher of '
            '${schoolClass.name}.';
        write = (service) => service.assignClassTeacher(
          classId: schoolClass.id,
          teacherId: teacher.id,
        );
      case AssignmentAction.remove:
        if (previous == null) return;
        confirmed = await _confirm(
          title: 'Remove class teacher?',
          message:
              'Remove ${_teacherName(previous)} as class teacher of '
              '${schoolClass.name}? The class will have no class teacher.',
          action: 'Remove',
        );
        done = '${schoolClass.name} no longer has a class teacher.';
        write = (service) => service.removeClassTeacher(schoolClass.id);
    }
    if (!confirmed || !mounted) return;

    final service = context.read<TeacherService>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await write(service);
      messenger.showSnackBar(SnackBar(content: Text(done)));
      if (mounted) {
        setState(() {
          _teacherId = null;
          _classId = null;
          _action = null;
        });
      }
    } on AssignmentException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      debugPrint('Could not save the assignment: $error');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Couldn’t save. Check your connection and try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Attendance'),
    body: _body(),
  );

  Widget _body() {
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: [
          LoadError(
            message: 'Couldn’t load teachers and classes.',
            onRetry: () => setState(_listen),
          ),
        ],
      );
    }
    if (_teachers == null || _classes == null) {
      return const LoadingIndicator(label: 'Loading teachers and classes');
    }
    final text = Theme.of(context).textTheme;
    final teacher = _teacher, schoolClass = _class, note = _note;
    final gap = const SizedBox(height: AppSpacing.section);
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const Key('assignment-scroll'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              8,
              AppSpacing.screen,
              AppSpacing.section,
            ),
            children: [
              Semantics(
                header: true,
                child: Text('Teacher assignment', style: text.headlineSmall),
              ),
              gap,
              // Removing needs only the class: its current teacher is the
              // one removed.
              if (_action != AssignmentAction.remove) ...[
                PickerField(
                  key: const Key('teacher-field'),
                  label: 'Teacher',
                  hint: 'Type in a teacher’s name or choose…',
                  value: teacher?.displayName,
                  detail: teacher == null ? null : _classesOf(teacher),
                  onTap: _saving ? null : _pickTeacher,
                ),
                gap,
              ],
              PickerField(
                key: const Key('class-field'),
                label: 'Class',
                hint: 'Type in a class name or choose…',
                value: schoolClass?.name,
                detail: schoolClass == null
                    ? null
                    : _classTeacherOf(schoolClass),
                onTap: _saving ? null : _pickClass,
              ),
              gap,
              PickerField(
                key: const Key('action-field'),
                label: 'Action',
                hint: 'Choose an action…',
                value: _action?.label,
                onTap: _saving ? null : _pickAction,
              ),
              if (note != null) ...[
                gap,
                EmptyMessage(
                  key: const Key('assignment-note'),
                  icon: Icons.info_outline_rounded,
                  message: note,
                ),
              ],
            ],
          ),
        ),
        _Footer(
          label: (_action ?? AssignmentAction.assign).button,
          saving: _saving,
          onPressed: _canSave ? _save : null,
        ),
      ],
    );
  }
}

/// The sign-up note and the save button, kept above the navigation bar.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.label,
    required this.saving,
    required this.onPressed,
  });

  final String label;
  final bool saving;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: AppColors.scheduleDivider)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screen,
        vertical: 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Replaces the design's "Add Teacher" button: teachers create
          // their own accounts.
          Row(
            children: [
              const Icon(Icons.person_add_alt_rounded, color: AppColors.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Teacher not listed? Ask them to sign up in the app first.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('assignment-submit'),
            // The theme's colours: white on AppTheme.primaryButton's light
            // green is below 4.5:1.
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSizes.controlHeight),
            ),
            onPressed: onPressed,
            child: saving
                ? const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      semanticsLabel: 'Saving',
                    ),
                  )
                : Text(label),
          ),
        ],
      ),
    ),
  );
}
