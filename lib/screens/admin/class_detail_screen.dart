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
/// show on request. A student or class added by mistake can be deleted, but
/// not one with attendance records. Students are not moved to another class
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

  /// The class's students, active, archived and past; null while loading.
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

  /// Deletes [student] once the admin confirms, unless they have
  /// attendance records.
  Future<void> _deleteStudent(Student student) async {
    final admin = context.read<SchoolAdminService>();
    final deleted = await _DeleteDialog.show(
      context,
      title: 'Delete student?',
      message:
          '${student.name} will be deleted permanently. This only works for '
          'a student with no attendance records.',
      onDelete: () => admin.deleteStudent(student.id),
    );
    if (deleted && mounted) _say('Student deleted.');
  }

  /// Deletes the class once the admin confirms, unless it has students or
  /// attendance records, then goes back to Manage Classes.
  Future<void> _deleteClass(SchoolClass schoolClass) async {
    final admin = context.read<SchoolAdminService>();
    final deleted = await _DeleteDialog.show(
      context,
      title: 'Delete class?',
      message:
          '${schoolClass.name} will be deleted permanently. This only works '
          'for a class with no students and no attendance records.',
      onDelete: () => admin.deleteClass(schoolClass.id),
    );
    if (!deleted || !mounted) return;
    _say('Class deleted.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final notReady = loadingOrError();
    final schoolClass = notReady == null ? classById(widget.classId) : null;
    return Scaffold(
      appBar: SectionAppBar(
        title: 'Class Details',
        actions: [
          if (schoolClass != null)
            IconButton(
              key: const Key('delete-class'),
              tooltip: 'Delete ${schoolClass.name}',
              onPressed: () => _deleteClass(schoolClass),
              icon: Icon(
                Icons.delete_outline_rounded,
                color: AppColors.navyMuted,
              ),
            ),
        ],
      ),
      body: notReady ?? _body(),
    );
  }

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
    final past = [
      for (final s in students)
        if (s.status == StudentStatus.pastStudent) s,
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
        if (past.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.section),
          _ListHeading(
            key: const Key('past-heading'),
            title: 'Past students',
            count: past.length,
          ),
          for (final (i, student) in past.indexed) ...[
            if (i > 0) const Divider(height: 1),
            _PastStudentTile(
              key: Key('student-${student.id}'),
              student: student,
            ),
          ],
        ],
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
        onDelete: () => _deleteStudent(student),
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
/// with buttons to archive or restore them and to delete them.
class _StudentTile extends StatelessWidget {
  const _StudentTile({
    super.key,
    required this.student,
    required this.onEdit,
    required this.onToggleArchived,
    required this.onDelete,
  });

  final Student student;
  final VoidCallback onEdit;
  final VoidCallback onToggleArchived;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final archived = student.status == StudentStatus.archived;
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
              child: _StudentNames(student: student),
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
        IconButton(
          key: Key('delete-${student.id}'),
          tooltip: 'Delete ${student.name}',
          onPressed: onDelete,
          icon: Icon(Icons.delete_outline_rounded, color: AppColors.navyMuted),
        ),
      ],
    );
  }
}

/// A student who graduated. Read-only: only undoing the year-end promotion
/// changes them.
class _PastStudentTile extends StatelessWidget {
  const _PastStudentTile({super.key, required this.student});

  final Student student;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      children: [Expanded(child: _StudentNames(student: student))],
    ),
  );
}

/// A student's name over their guardian's, if recorded.
class _StudentNames extends StatelessWidget {
  const _StudentNames({required this.student});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final guardian = student.guardianName.trim();
    return ConstrainedBox(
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
                style: text.bodyMedium?.copyWith(color: AppColors.navyMuted),
              ),
          ],
        ),
      ),
    );
  }
}

/// Confirms a delete, runs [onDelete] and stays open while it does. When it
/// is refused, e.g. for a student with attendance records, says why and can
/// only be closed; after any other failure it can be tried again.
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({
    required this.title,
    required this.message,
    required this.onDelete,
  });

  final String title;
  final String message;
  final Future<void> Function() onDelete;

  /// Shows the dialog over [context]; true once [onDelete] has succeeded,
  /// false when closed.
  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    required Future<void> Function() onDelete,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) =>
            _DeleteDialog(title: title, message: message, onDelete: onDelete),
      ) ==
      true;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  bool _deleting = false;

  /// Why the last try failed; null before one has.
  String? _problem;

  /// Whether trying again could work.
  bool _canRetry = true;

  Future<void> _delete() async {
    setState(() {
      _deleting = true;
      _problem = null;
    });
    String problem;
    var canRetry = true;
    try {
      await widget.onDelete();
      if (mounted) Navigator.pop(context, true);
      return;
    } on TeacherDataException catch (error) {
      problem = error.message;
      canRetry = error is DeleteNeedsInternetException;
    } catch (error) {
      debugPrint('Could not delete: $error');
      problem = 'Couldn’t delete. Check your connection and try again.';
    }
    if (!mounted) return;
    setState(() {
      _deleting = false;
      _problem = problem;
      _canRetry = canRetry;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Stays until the delete is done, so its result is always shown.
    canPop: !_deleting,
    child: AlertDialog(
      title: Text(widget.title),
      // Announced by screen readers when the reason replaces the question.
      content: SingleChildScrollView(
        child: Semantics(
          liveRegion: _problem != null,
          child: Text(_problem ?? widget.message),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _deleting ? null : () => Navigator.pop(context, false),
          child: Text(_canRetry ? 'Cancel' : 'Close'),
        ),
        if (_canRetry)
          FilledButton(
            key: const Key('confirm-delete'),
            style: destructiveButtonStyle(context),
            onPressed: _deleting ? null : _delete,
            child: _deleting
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      semanticsLabel: 'Deleting',
                    ),
                  )
                : Text(_problem == null ? 'Delete' : 'Try again'),
          ),
      ],
    ),
  );
}
