import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/fill_scroll_view.dart';
import '../../widgets/section_app_bar.dart';
import 'remove_class_teacher_screen.dart';
import 'teacher_assignment_screen.dart';

/// The Attendance tab's first page (design 9_attendanceAdmin): the way to
/// the day's submissions (FR-05), and to assigning and removing class
/// teachers (FR-01).
class AttendanceHubScreen extends StatelessWidget {
  const AttendanceHubScreen({super.key, required this.onViewSubmissions});

  /// Opens the day's submissions.
  final VoidCallback onViewSubmissions;

  static const assignTeacherTitle = 'Assign teacher to class';
  static const removeTeacherTitle = 'Remove teacher from class';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Attendance'),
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
                _HubButton(
                  key: const Key('view-submissions'),
                  icon: Icons.fact_check_rounded,
                  label: 'View attendance submission',
                  onPressed: onViewSubmissions,
                ),
                const SizedBox(height: AppSpacing.section),
                _HubButton(
                  key: const Key('assign-teacher'),
                  icon: Icons.assignment_ind_rounded,
                  label: assignTeacherTitle,
                  onPressed: () =>
                      TeacherAssignmentScreen.open(Navigator.of(context)),
                ),
                const SizedBox(height: AppSpacing.section),
                _HubButton(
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

/// A large full-width button with an icon.
class _HubButton extends StatelessWidget {
  const _HubButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    // The theme's colours: white on AppTheme.primaryButton's light green
    // is below 4.5:1.
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(72),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    onPressed: onPressed,
    child: Row(
      children: [
        Icon(icon, size: 28),
        const SizedBox(width: 16),
        Expanded(child: Text(label)),
        const Icon(Icons.chevron_right_rounded),
      ],
    ),
  );
}
