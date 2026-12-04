import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/school_class.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/search_picker.dart';
import '../../widgets/section_app_bar.dart';
import 'class_teacher_common.dart';

/// Leaves a class with no class teacher (FR-01). The class's teacher loses
/// it from their own classes too (`TeacherService.removeClassTeacher`).
class RemoveClassTeacherScreen extends StatefulWidget {
  const RemoveClassTeacherScreen({super.key});

  /// Opens the screen on [navigator].
  static Future<void> open(NavigatorState navigator) => navigator.push(
    MaterialPageRoute<void>(builder: (_) => const RemoveClassTeacherScreen()),
  );

  @override
  State<RemoveClassTeacherScreen> createState() =>
      _RemoveClassTeacherScreenState();
}

class _RemoveClassTeacherScreenState extends State<RemoveClassTeacherScreen>
    with ClassTeacherData {
  String? _classId;

  /// The chosen class, while it still has a class teacher.
  SchoolClass? get _chosen {
    final schoolClass = classById(_classId);
    return schoolClass?.teacherId == null ? null : schoolClass;
  }

  /// Set when the chosen class lost its teacher elsewhere, e.g. another
  /// admin removed them first.
  String? get _note {
    final schoolClass = classById(_classId);
    if (schoolClass == null || schoolClass.teacherId != null || saving) {
      return null;
    }
    return '${schoolClass.name} no longer has a class teacher. '
        'Choose another class.';
  }

  Future<void> _pickClass() async {
    final assigned = [
      for (final schoolClass in classes ?? const <SchoolClass>[])
        if (schoolClass.isAssigned) schoolClass,
    ];
    final id = await SearchPickerPage.open<String>(
      Navigator.of(context),
      title: 'Choose a class',
      searchLabel: 'Search classes',
      emptyMessage: 'No classes have a class teacher yet.',
      selected: _chosen?.id,
      options: [
        for (final schoolClass in assigned)
          PickerOption(
            value: schoolClass.id,
            title: schoolClass.name,
            subtitle: classTeacherOf(schoolClass),
          ),
      ],
    );
    if (id != null && mounted) setState(() => _classId = id);
  }

  Future<void> _remove() async {
    final schoolClass = _chosen;
    final uid = schoolClass?.teacherId;
    if (schoolClass == null || uid == null) return;
    final teacher = teacherById(uid);
    final confirmed = await confirm(
      title: 'Remove class teacher?',
      message: teacher == null
          ? 'Remove the class teacher of ${schoolClass.name}? Their account '
                'is no longer listed.'
          : 'Remove ${teacher.displayName} as class teacher of '
                '${schoolClass.name}? ${teacher.displayName} will no longer '
                'see this class.',
      action: 'Remove',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await save(
      (service) => service.removeClassTeacher(schoolClass.id),
      done: '${schoolClass.name} now has no class teacher.',
      reset: () => _classId = null,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Attendance'),
    body: loadingOrError() ?? _form(),
  );

  Widget _form() {
    final text = Theme.of(context).textTheme;
    final schoolClass = _chosen, note = _note;
    const gap = SizedBox(height: AppSpacing.section);
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const Key('remove-scroll'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              8,
              AppSpacing.screen,
              AppSpacing.section,
            ),
            children: [
              Semantics(
                header: true,
                child: Text('Remove class teacher', style: text.headlineSmall),
              ),
              gap,
              PickerField(
                key: const Key('remove-class-field'),
                label: 'Class',
                hint: 'Type in a class name or choose…',
                value: schoolClass?.name,
                onTap: saving ? null : _pickClass,
              ),
              if (schoolClass != null) ...[
                gap,
                _CurrentTeacherCard(
                  teacher: teacherName(schoolClass.teacherId!),
                  otherClasses: classNamesOf(
                    schoolClass.teacherId!,
                    except: schoolClass.id,
                  ),
                ),
              ],
              if (note != null) ...[
                gap,
                EmptyMessage(
                  key: const Key('remove-note'),
                  icon: Icons.info_outline_rounded,
                  message: note,
                ),
              ],
            ],
          ),
        ),
        ClassTeacherFooter(
          buttonKey: const Key('remove-submit'),
          label: 'Remove',
          destructive: true,
          saving: saving,
          onPressed: schoolClass != null && !saving ? _remove : null,
        ),
      ],
    );
  }
}

/// Who teaches the chosen class, and what else they teach. Read-only, and
/// read by screen readers as one item.
class _CurrentTeacherCard extends StatelessWidget {
  const _CurrentTeacherCard({
    required this.teacher,
    required this.otherClasses,
  });

  final String teacher;
  final List<String> otherClasses;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Card(
        key: const Key('current-teacher-card'),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.card),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.person_rounded, color: AppColors.blue),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Current class teacher: $teacher',
                      style: text.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      otherClasses.isEmpty
                          ? 'No other classes'
                          : 'Other classes: ${otherClasses.join(', ')}',
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.navyMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
