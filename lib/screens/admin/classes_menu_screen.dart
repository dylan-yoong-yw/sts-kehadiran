import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/fill_scroll_view.dart';
import '../../widgets/hub_button.dart';
import '../../widgets/section_app_bar.dart';
import 'manage_classes_screen.dart';
import 'remove_class_teacher_screen.dart';
import 'student_management_screen.dart';
import 'teacher_assignment_screen.dart';
import 'transfer_student_screen.dart';

/// The Classes tab's first page, Student Management (FR-02, design
/// 10_studentMgmtAdmin): the way to the student list, to setting up
/// classes and their students, to transferring a student (FR-09), and to
/// assigning and removing class teachers (FR-01). Each opens on the tab's
/// own page stack, with a back button.
class ClassesMenuScreen extends StatelessWidget {
  const ClassesMenuScreen({super.key});

  static const viewStudentListTitle = 'View Student List';
  static const manageClassesTitle = 'Manage Classes';
  static const transferStudentTitle = 'Transfer Student Record';
  static const assignTeacherTitle = 'Assign teacher to class';
  static const removeTeacherTitle = 'Remove teacher from class';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Student Management'),
    body: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        // The buttons sit in the middle of the page, as in the design, and
        // scroll when large text makes them taller than the screen.
        child: FillScrollView(
          sections: [
            const SizedBox(height: AppSpacing.section),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HubButton(
                  key: const Key('view-student-list'),
                  icon: Icons.groups_rounded,
                  label: viewStudentListTitle,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const StudentManagementScreen(),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.section),
                HubButton(
                  key: const Key('manage-classes'),
                  icon: Icons.class_rounded,
                  label: manageClassesTitle,
                  onPressed: () =>
                      ManageClassesScreen.open(Navigator.of(context)),
                ),
                const SizedBox(height: AppSpacing.section),
                HubButton(
                  key: const Key('transfer-student-record'),
                  icon: Icons.swap_horiz_rounded,
                  label: transferStudentTitle,
                  onPressed: () =>
                      TransferStudentScreen.open(Navigator.of(context)),
                ),
                const SizedBox(height: AppSpacing.section),
                HubButton(
                  key: const Key('assign-teacher'),
                  icon: Icons.assignment_ind_rounded,
                  label: assignTeacherTitle,
                  onPressed: () =>
                      TeacherAssignmentScreen.open(Navigator.of(context)),
                ),
                const SizedBox(height: AppSpacing.section),
                HubButton(
                  key: const Key('remove-teacher'),
                  icon: Icons.person_remove_rounded,
                  label: removeTeacherTitle,
                  onPressed: () =>
                      RemoveClassTeacherScreen.open(Navigator.of(context)),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.section),
          ],
        ),
      ),
    ),
  );
}
