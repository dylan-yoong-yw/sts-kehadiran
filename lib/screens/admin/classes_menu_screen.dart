import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/feature_tile.dart';
import '../../widgets/fill_scroll_view.dart';
import '../../widgets/placeholder_page.dart';
import '../../widgets/section_app_bar.dart';
import 'manage_classes_screen.dart';
import 'remove_class_teacher_screen.dart';
import 'student_management_screen.dart';
import 'teacher_assignment_screen.dart';
import 'transfer_student_screen.dart';

/// The Classes tab's first page, Student Management (FR-02, design
/// 10_studentMgmtAdmin): the way to the student list, to setting up
/// classes and their students, to transferring a student (FR-09), and to
/// assigning and removing class teachers (FR-01), and to the monthly
/// attendance report with its AI summary (FR-05, FR-AI-01), a placeholder
/// for now. Each opens on the tab's own page stack, with a back button.
///
/// The options are [FeatureTile]s in a 2-column grid; with an odd number of
/// them the last is centred on its own row. With large system text (x2.0) or on a narrow screen
/// (under [narrowWidth] dp) they stack in one column, so titles never cut
/// off; the page scrolls when they are taller than the screen.
class ClassesMenuScreen extends StatelessWidget {
  const ClassesMenuScreen({super.key});

  static const viewStudentListTitle = 'View Student List';
  static const manageClassesTitle = 'Manage Classes';
  static const transferStudentTitle = 'Transfer Student Record';
  static const assignTeacherTitle = 'Assign teacher to class';
  static const removeTeacherTitle = 'Remove teacher from class';
  static const monthlyReportTitle = 'Generate Monthly Report';

  /// Title of the monthly report's placeholder page.
  static const monthlyReportPageTitle = 'Monthly Report';

  /// What the monthly report's placeholder page says.
  static const monthlyReportMessage =
      'Coming soon: monthly attendance reports for each class, with an AI '
      'summary.';

  /// Screens narrower than this show the tiles in one column.
  static const narrowWidth = 360.0;

  /// System text scales from this up show the tiles in one column.
  static const largeTextScale = 2.0;

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    final options = <(Key, IconData, String, VoidCallback)>[
      (
        const Key('view-student-list'),
        Icons.groups_rounded,
        viewStudentListTitle,
        () => navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => const StudentManagementScreen(),
          ),
        ),
      ),
      (
        const Key('manage-classes'),
        Icons.class_rounded,
        manageClassesTitle,
        () => ManageClassesScreen.open(navigator),
      ),
      (
        const Key('transfer-student-record'),
        Icons.swap_horiz_rounded,
        transferStudentTitle,
        () => TransferStudentScreen.open(navigator),
      ),
      (
        const Key('assign-teacher'),
        Icons.assignment_ind_rounded,
        assignTeacherTitle,
        () => TeacherAssignmentScreen.open(navigator),
      ),
      (
        const Key('remove-teacher'),
        Icons.person_remove_rounded,
        removeTeacherTitle,
        () => RemoveClassTeacherScreen.open(navigator),
      ),
      (
        const Key('monthly-report'),
        Icons.assessment_rounded,
        monthlyReportTitle,
        () => PlaceholderPage.open(
          context,
          monthlyReportPageTitle,
          message: monthlyReportMessage,
        ),
      ),
    ];
    final oneColumn =
        MediaQuery.sizeOf(context).width < narrowWidth ||
        MediaQuery.textScalerOf(context).scale(1) >= largeTextScale;
    const gap = AppSpacing.section;

    return Scaffold(
      appBar: const SectionAppBar(title: 'Student Management'),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          // The tiles sit in the middle of the page, as in the design, and
          // scroll when large text makes them taller than the screen.
          child: FillScrollView(
            sections: [
              const SizedBox(height: gap),
              LayoutBuilder(
                builder: (context, box) {
                  final columns = oneColumn ? 1 : 2;
                  final tileWidth =
                      (box.maxWidth - gap * (columns - 1)) / columns;
                  // Square-ish in the grid, a shorter bar in one column, and
                  // all as tall as the longest title needs.
                  final minHeight = [
                    oneColumn ? 120.0 : tileWidth * 0.85,
                    for (final (_, _, label, _) in options)
                      FeatureTile.heightFor(context, label, tileWidth),
                  ].reduce(math.max);
                  final rows = [
                    for (var i = 0; i < options.length; i += columns)
                      options.sublist(
                        i,
                        (i + columns).clamp(0, options.length),
                      ),
                  ];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (r, row) in rows.indexed) ...[
                        if (r > 0) const SizedBox(height: gap),
                        // Tiles in a row match the tallest one's height.
                        IntrinsicHeight(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (c, (key, icon, label, onPressed))
                                  in row.indexed) ...[
                                if (c > 0) const SizedBox(width: gap),
                                SizedBox(
                                  width: tileWidth,
                                  child: FeatureTile(
                                    key: key,
                                    icon: icon,
                                    label: label,
                                    minHeight: minHeight,
                                    onPressed: onPressed,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: gap),
            ],
          ),
        ),
      ),
    );
  }
}
