import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'transfer_student_screen.dart';
import '../../core/theme.dart';
import '../../models/school_class.dart';
import '../../models/student.dart';
import '../../services/class_service.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/search_picker.dart';
import '../../widgets/section_app_bar.dart';
import '../../widgets/student_list.dart';
import '../shared/student_details_screen.dart';
import 'teachers_and_classes_data.dart';

/// The admin's Student Management (FR-02, designs 5_myStudents and
/// 10_studentMgmtAdmin3): choose any class in the school, see its active
/// students A-Z under letter headings, and open one to see their details.
///
/// The chosen class is kept in this screen's state, which the admin's
/// Classes tab keeps alive until sign-out. Adding, editing, archiving and
/// transferring students come later.
class StudentManagementScreen extends StatefulWidget {
  const StudentManagementScreen({super.key});

  @override
  State<StudentManagementScreen> createState() =>
      _StudentManagementScreenState();
}

class _StudentManagementScreenState extends State<StudentManagementScreen>
    with TeachersAndClassesData {
  String? _classId;

  StreamSubscription<List<Student>>? _studentsSub;

  /// The chosen class's students, active and archived; null while loading.
  List<Student>? _students;
  Object? _studentsError;

  /// The chosen class, looked up in the latest list so a rename shows; null
  /// when none is chosen or it no longer exists.
  SchoolClass? get _chosen => classById(_classId);

  @override
  void dispose() {
    _studentsSub?.cancel();
    super.dispose();
  }

  void _watchStudents() {
    _studentsSub?.cancel();
    _students = null;
    _studentsError = null;
    final classId = _classId;
    if (classId == null) return;
    _studentsSub = context
        .read<ClassService>()
        .watchStudents(classId)
        .listen(
          (value) => setState(() => _students = value),
          onError: (Object error) {
            debugPrint('Could not load students: $error');
            if (mounted) setState(() => _studentsError = error);
          },
        );
  }

  Future<void> _pickClass() async {
    final id = await pickClass(selected: _classId);
    if (id == null || id == _classId || !mounted) return;
    setState(() {
      _classId = id;
      _watchStudents();
    });
  }

  void _open(Student student, SchoolClass schoolClass) =>
      StudentDetailsScreen.open(
        Navigator.of(context),
        student: student,
        className: schoolClass.name,
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Student Management'),
    body: loadingOrError() ?? _body(),
  );

  Widget _body() {
    final schoolClass = _chosen;
    final noClasses = classes!.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Stays at the top while the student list scrolls.
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            8,
            AppSpacing.screen,
            8,
          ),
          child: PickerField(
            key: const Key('student-class-field'),
            label: 'Select Class',
            hint: 'Type in a class name or choose…',
            value: schoolClass?.name,
            detail: schoolClass == null ? null : classTeacherOf(schoolClass),
            onTap: noClasses ? null : _pickClass,
          ),
        ),
        if (!noClasses)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              0,
              AppSpacing.screen,
              8,
            ),
            child: OutlinedButton.icon(
              key: const Key('open-transfer-student'),
              onPressed: () => TransferStudentScreen.open(
                Navigator.of(context),
                initialClassId: _classId,
              ),
              icon: const Icon(Icons.swap_horiz_rounded),
              label: const Text('Transfer student'),
            ),
          ),
        Expanded(
          child: noClasses
              ? _message(Icons.info_outline_rounded, 'No classes yet.')
              : schoolClass == null
              ? _message(
                  Icons.touch_app_rounded,
                  'Choose a class to see its students.',
                )
              : _studentList(schoolClass),
        ),
      ],
    );
  }

  Widget _studentList(SchoolClass schoolClass) {
    if (_studentsError != null) {
      return _scroll([
        LoadError(
          message: 'Couldn’t load the students of ${schoolClass.name}.',
          onRetry: () => setState(_watchStudents),
        ),
      ]);
    }
    final students = _students;
    if (students == null) {
      return const LoadingIndicator(label: 'Loading students');
    }
    final active = [
      for (final s in students)
        if (s.status == StudentStatus.active) s,
    ];
    if (active.isEmpty) {
      return _scroll([
        const _ListHeading(count: null),
        const EmptyMessage(
          icon: Icons.info_outline_rounded,
          message: 'No students in this class yet.',
        ),
      ]);
    }
    // The heading, then each letter followed by its students.
    final items = <Object>[
      for (final group in groupStudentsByInitial(active)) ...[
        group.letter,
        ...group.students,
      ],
    ];
    return ListView.builder(
      key: const Key('student-list'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        AppSpacing.section,
      ),
      itemCount: items.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return _ListHeading(count: active.length);
        final item = items[i - 1];
        if (item is String) {
          return LetterHeading(item, key: Key('letter-$item'));
        }
        final student = item as Student;
        final nextIsStudent = i < items.length && items[i] is Student;
        return Column(
          key: Key('student-${student.id}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            StudentRow(
              student: student,
              onTap: () => _open(student, schoolClass),
            ),
            if (nextIsStudent) const Divider(),
          ],
        );
      },
    );
  }

  Widget _scroll(List<Widget> children) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
    children: children,
  );

  Widget _message(IconData icon, String message) =>
      _scroll([EmptyMessage(icon: icon, message: message)]);
}

/// "Student list", with how many students there are (none while empty).
class _ListHeading extends StatelessWidget {
  const _ListHeading({required this.count});

  final int? count;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final count = this.count;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      // Side by side, or the count under the heading with large text.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 12,
        children: [
          // Its own node, so the count is not read as part of the heading.
          Semantics(
            container: true,
            header: true,
            child: Text(
              'Student list',
              style: text.titleSmall?.copyWith(color: AppColors.navy),
            ),
          ),
          if (count != null)
            Text(
              studentCount(count),
              key: const Key('student-count'),
              style: text.bodyMedium?.copyWith(color: AppColors.navyMuted),
            ),
        ],
      ),
    );
  }
}
