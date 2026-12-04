import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/teacher_service.dart';
import '../../models/school_class.dart';
import '../../models/teacher.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/search_picker.dart';
import '../../widgets/section_app_bar.dart';
import 'class_teacher_common.dart';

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

class _TeacherAssignmentScreenState extends State<TeacherAssignmentScreen>
    with ClassTeacherData {
  String? _teacherId;
  String? _classId;
  AssignmentAction? _action;

  // The chosen items, looked up in the latest lists so they stay current.
  Teacher? get _teacher => teacherById(_teacherId);
  SchoolClass? get _class => classById(_classId);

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
            : '${teacherName(uid)} will no longer be the class teacher of '
                  '${schoolClass.name}.';
      case null:
    }
    return null;
  }

  bool get _canSave {
    final schoolClass = _class;
    if (saving || schoolClass == null) return false;
    return switch (_action) {
      AssignmentAction.assign =>
        _teacher != null && schoolClass.teacherId != _teacherId,
      AssignmentAction.remove => schoolClass.teacherId != null,
      null => false,
    };
  }

  Future<void> _pickTeacher() async {
    final list = teachers ?? const <Teacher>[];
    final id = await SearchPickerPage.open<String>(
      Navigator.of(context),
      title: 'Choose a teacher',
      searchLabel: 'Search teachers',
      emptyMessage: 'No teachers have signed up yet.',
      selected: _teacherId,
      options: [
        for (final teacher in list)
          PickerOption(
            value: teacher.id,
            title: teacher.displayName,
            subtitle: classesOf(teacher),
          ),
      ],
    );
    if (id != null && mounted) setState(() => _teacherId = id);
  }

  Future<void> _pickClass() async {
    final list = classes ?? const <SchoolClass>[];
    final id = await SearchPickerPage.open<String>(
      Navigator.of(context),
      title: 'Choose a class',
      searchLabel: 'Search classes',
      emptyMessage: 'No classes yet.',
      selected: _classId,
      options: [
        for (final schoolClass in list)
          PickerOption(
            value: schoolClass.id,
            title: schoolClass.name,
            subtitle: classTeacherOf(schoolClass),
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
            ? await confirm(
                title: 'Assign class teacher?',
                message:
                    'Assign ${teacher.displayName} as class teacher of '
                    '${schoolClass.name}?',
                action: 'Assign',
              )
            : await confirm(
                title: 'Replace class teacher?',
                message:
                    '${schoolClass.name} is currently assigned to '
                    '${teacherName(previous)}. Replace with '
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
        confirmed = await confirm(
          title: 'Remove class teacher?',
          message:
              'Remove ${teacherName(previous)} as class teacher of '
              '${schoolClass.name}? The class will have no class teacher.',
          action: 'Remove',
        );
        done = '${schoolClass.name} no longer has a class teacher.';
        write = (service) => service.removeClassTeacher(schoolClass.id);
    }
    if (!confirmed || !mounted) return;
    await save(
      write,
      done: done,
      reset: () {
        _teacherId = null;
        _classId = null;
        _action = null;
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Attendance'),
    body: _body(),
  );

  Widget _body() {
    final waiting = loadingOrError();
    if (waiting != null) return waiting;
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
                  detail: teacher == null ? null : classesOf(teacher),
                  onTap: saving ? null : _pickTeacher,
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
                    : classTeacherOf(schoolClass),
                onTap: saving ? null : _pickClass,
              ),
              gap,
              PickerField(
                key: const Key('action-field'),
                label: 'Action',
                hint: 'Choose an action…',
                value: _action?.label,
                onTap: saving ? null : _pickAction,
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
        ClassTeacherFooter(
          buttonKey: const Key('assignment-submit'),
          note: const SignUpNote(),
          label: (_action ?? AssignmentAction.assign).button,
          saving: saving,
          onPressed: _canSave ? _save : null,
        ),
      ],
    );
  }
}
