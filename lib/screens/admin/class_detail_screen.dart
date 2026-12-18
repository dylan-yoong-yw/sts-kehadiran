import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/school_class.dart';
import '../../models/student.dart';
import '../../services/class_service.dart';
import '../../services/save_result.dart';
import '../../services/school_admin_service.dart';
import '../../services/teacher_exceptions.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/section_app_bar.dart';
import '../../widgets/student_form_dialog.dart';
import '../../widgets/student_list.dart';
import 'class_teacher_common.dart';
import 'teacher_assignment_screen.dart';
import 'teachers_and_classes_data.dart';

/// One class in Manage Classes (FR-02, admin side): its class teacher, with
/// a way to assign one, and its students A-Z. The admin adds a student,
/// taps one to edit them, and archives or restores them; archived students
/// show on request. Students are never deleted or moved to another class
/// here.
class ClassDetailScreen extends StatefulWidget {
  const ClassDetailScreen({super.key, required this.classId});

  final String classId;

  /// Opens the class [classId] on [navigator].
  static Future<void> open(
    NavigatorState navigator, {
    required String classId,
  }) => navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => ClassDetailScreen(classId: classId),
    ),
  );

  @override
  State<ClassDetailScreen> createState() => _ClassDetailScreenState();
}

class _ClassDetailScreenState extends State<ClassDetailScreen>
    with TeachersAndClassesData {
  StreamSubscription<List<Student>>? _studentsSub;

  /// The class's students, active and archived; null while loading.
  List<Student>? _students;
  Object? _studentsError;

  bool _showArchived = false;

  @override
  void initState() {
    super.initState();
    _watchStudents();
  }

  @override
  void dispose() {
    _studentsSub?.cancel();
    super.dispose();
  }

  void _watchStudents() {
    _studentsSub?.cancel();
    _students = null;
    _studentsError = null;
    _studentsSub = context
        .read<ClassService>()
        .watchStudents(widget.classId)
        .listen(
          (value) {
            if (mounted) setState(() => _students = value);
          },
          onError: (Object error) {
            debugPrint('Could not load students: $error');
            if (mounted) setState(() => _studentsError = error);
          },
        );
  }

  void _say(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  /// Adds a student to the class, or edits [student].
  Future<void> _editStudent([Student? student]) async {
    final admin = context.read<SchoolAdminService>();
    SaveResult? result;
    final saved = await StudentFormDialog.show(
      context,
      student: student,
      onSave: (values) async {
        result = student == null
            ? (await admin.addStudent(
                widget.classId,
                name: values.name,
                guardianName: values.guardianName,
                guardianPhone: values.guardianPhone,
              )).result
            : await admin.updateStudent(
                student.id,
                name: values.name,
                guardianName: values.guardianName,
                guardianPhone: values.guardianPhone,
              );
      },
    );
    if (saved && mounted) _say(savedMessage(result!, sent: 'Student saved.'));
  }

  /// Archives an active [student] or restores an archived one, once the
  /// admin confirms.
  Future<void> _toggleArchived(Student student) async {
    final archiving = student.status == StudentStatus.active;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(archiving ? 'Archive student?' : 'Restore student?'),
        content: Text(
          archiving
              ? '${student.name} will no longer appear in new attendance '
                    'registers.'
              : '${student.name} will appear in new attendance registers '
                    'again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm-archive'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(archiving ? 'Archive' : 'Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final admin = context.read<SchoolAdminService>();
    try {
      final result = archiving
          ? await admin.archiveStudent(student.id)
          : await admin.restoreStudent(student.id);
      if (mounted) {
        _say(
          savedMessage(
            result,
            sent: archiving ? 'Student archived.' : 'Student restored.',
          ),
        );
      }
    } on TeacherDataException catch (error) {
      if (mounted) _say(error.message);
    } catch (error) {
      debugPrint('Could not change the student: $error');
      if (mounted) _say(couldNotSaveMessage);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Student Management'),
    body: loadingOrError() ?? _body(),
  );

  Widget _body() {
    final schoolClass = classById(widget.classId);
    if (schoolClass == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: const [
          EmptyMessage(
            icon: Icons.info_outline_rounded,
            message: 'This class could not be found.',
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            key: const Key('class-detail-list'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              8,
              AppSpacing.screen,
              AppSpacing.section,
            ),
            children: [
              ..._header(schoolClass),
              ..._studentSections(schoolClass),
            ],
          ),
        ),
        ClassTeacherFooter(
          buttonKey: const Key('add-student'),
          label: 'Add student',
          saving: false,
          onPressed: _students == null ? null : _editStudent,
        ),
      ],
    );
  }

  List<Widget> _header(SchoolClass schoolClass) {
    final text = Theme.of(context).textTheme;
    return [
      Semantics(
        header: true,
        child: Text(schoolClass.name, style: text.headlineSmall),
      ),
      const SizedBox(height: 4),
      Text(
        classTeacherOf(schoolClass),
        key: const Key('class-teacher'),
        style: text.bodyLarge?.copyWith(color: AppColors.navyMuted),
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          key: const Key('assign-class-teacher'),
          onPressed: () => TeacherAssignmentScreen.open(
            Navigator.of(context),
            initialClassId: schoolClass.id,
          ),
          icon: const Icon(Icons.assignment_ind_rounded),
          label: Text(
            schoolClass.isAssigned
                ? 'Change class teacher'
                : 'Assign class teacher',
          ),
        ),
      ),
      SwitchListTile(
        key: const Key('show-archived'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Show archived students'),
        value: _showArchived,
        onChanged: (value) => setState(() => _showArchived = value),
      ),
    ];
  }

  List<Widget> _studentSections(SchoolClass schoolClass) {
    if (_studentsError != null) {
      return [
        LoadError(
          message: 'Couldn’t load the students of ${schoolClass.name}.',
          onRetry: () => setState(_watchStudents),
        ),
      ];
    }
    final students = _students;
    if (students == null) {
      return const [LoadingIndicator(label: 'Loading students')];
    }
    final active = [
      for (final s in students)
        if (s.status == StudentStatus.active) s,
    ];
    final archived = [
      for (final s in students)
        if (s.status == StudentStatus.archived) s,
    ];
    return [
      _ListHeading(title: 'Student list', count: active.length),
      if (active.isEmpty)
        const EmptyMessage(
          icon: Icons.info_outline_rounded,
          message: 'No students in this class yet.',
        )
      else
        for (final group in groupStudentsByInitial(active)) ...[
          LetterHeading(group.letter, key: Key('letter-${group.letter}')),
          ..._rows(group.students),
        ],
      if (_showArchived) ...[
        const SizedBox(height: AppSpacing.section),
        _ListHeading(
          key: const Key('archived-heading'),
          title: 'Archived students',
          count: archived.length,
        ),
        if (archived.isEmpty)
          const EmptyMessage(
            icon: Icons.info_outline_rounded,
            message: 'No archived students.',
          )
        else
          ..._rows(archived),
      ],
    ];
  }

  /// A row for each of [students], with a line between them.
  List<Widget> _rows(List<Student> students) => [
    for (final (i, student) in students.indexed) ...[
      if (i > 0) const Divider(height: 1),
      _StudentTile(
        key: Key('student-${student.id}'),
        student: student,
        onEdit: () => _editStudent(student),
        onToggleArchived: () => _toggleArchived(student),
      ),
    ],
  ];
}

/// A list's heading with how many students it has, e.g. "Student list" and
/// "3 students".
class _ListHeading extends StatelessWidget {
  const _ListHeading({super.key, required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        // Its own node, so the count is not read as part of the heading.
        Semantics(
          container: true,
          header: true,
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: AppColors.navy),
          ),
        ),
        Text(
          studentCount(count),
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: AppColors.navyMuted),
        ),
      ],
    ),
  );
}

/// A student: their name and guardian, opening the edit form when tapped,
/// with a button to archive or restore them.
class _StudentTile extends StatelessWidget {
  const _StudentTile({
    super.key,
    required this.student,
    required this.onEdit,
    required this.onToggleArchived,
  });

  final Student student;
  final VoidCallback onEdit;
  final VoidCallback onToggleArchived;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final archived = student.status == StudentStatus.archived;
    final guardian = student.guardianName.trim();
    return Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            button: true,
            label: '${student.name}, edit',
            onTap: onEdit,
            excludeSemantics: true,
            child: InkWell(
              onTap: onEdit,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(student.name, style: text.bodyLarge),
                      if (guardian.isNotEmpty)
                        Text(
                          'Guardian: $guardian',
                          style: text.bodyMedium?.copyWith(
                            color: AppColors.navyMuted,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        IconButton(
          key: Key('${archived ? 'restore' : 'archive'}-${student.id}'),
          tooltip: '${archived ? 'Restore' : 'Archive'} ${student.name}',
          onPressed: onToggleArchived,
          icon: Icon(
            archived ? Icons.unarchive_outlined : Icons.archive_outlined,
            color: AppColors.navyMuted,
          ),
        ),
      ],
    );
  }
}
