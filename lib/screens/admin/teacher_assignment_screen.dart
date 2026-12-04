import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/school_class.dart';
import '../../models/teacher.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/search_picker.dart';
import '../../widgets/section_app_bar.dart';
import 'class_teacher_common.dart';

/// Assigns a class teacher (FR-01, design 9_assignTeacherAdmin). Each class
/// has at most one class teacher; a teacher may have several classes.
/// Removing a class teacher has its own screen, `RemoveClassTeacherScreen`.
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

  // The chosen items, looked up in the latest lists so they stay current.
  Teacher? get _teacher => teacherById(_teacherId);
  SchoolClass? get _class => classById(_classId);

  /// Why the button is disabled although both are chosen.
  String? get _note {
    final teacher = _teacher, schoolClass = _class;
    if (teacher == null || schoolClass?.teacherId != teacher.id) return null;
    return '${teacher.displayName} is already the class teacher of '
        '${schoolClass!.name}.';
  }

  bool get _canSave {
    final teacher = _teacher, schoolClass = _class;
    return !saving &&
        teacher != null &&
        schoolClass != null &&
        schoolClass.teacherId != teacher.id;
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

  Future<void> _assign() async {
    final schoolClass = _class, teacher = _teacher;
    if (schoolClass == null || teacher == null) return;
    final previous = schoolClass.teacherId;
    final confirmed = previous == null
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
    if (!confirmed || !mounted) return;
    await save(
      (service) => service.assignClassTeacher(
        classId: schoolClass.id,
        teacherId: teacher.id,
      ),
      done:
          '${teacher.displayName} is now the class teacher of '
          '${schoolClass.name}.',
      reset: () {
        _teacherId = null;
        _classId = null;
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Attendance'),
    body: loadingOrError() ?? _form(),
  );

  Widget _form() {
    final text = Theme.of(context).textTheme;
    final teacher = _teacher, schoolClass = _class, note = _note;
    const gap = SizedBox(height: AppSpacing.section);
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
              PickerField(
                key: const Key('teacher-field'),
                label: 'Teacher',
                hint: 'Type in a teacher’s name or choose…',
                value: teacher?.displayName,
                detail: teacher == null ? null : classesOf(teacher),
                onTap: saving ? null : _pickTeacher,
              ),
              gap,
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
          label: 'Assign',
          saving: saving,
          onPressed: _canSave ? _assign : null,
        ),
      ],
    );
  }
}
