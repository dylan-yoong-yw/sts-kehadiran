import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/student.dart';
import '../../widgets/info_section.dart';
import '../../widgets/section_app_bar.dart';

/// One student's details, read-only (FR-02, design 5_myStudents2): name,
/// class and emergency contact. The design's photo and home address are
/// not kept (PDPA data minimisation); editing, archiving, transfer and the
/// attendance record come later.
class StudentDetailsScreen extends StatelessWidget {
  const StudentDetailsScreen({
    super.key,
    required this.student,
    required this.className,
  });

  final Student student;

  /// The name of the student's class, e.g. "5 Bijak".
  final String className;

  /// Shown for a guardian's name or phone that was never filled in.
  static const notRecorded = 'Not recorded';

  /// Opens the page on [navigator].
  static Future<void> open(
    NavigatorState navigator, {
    required Student student,
    required String className,
  }) => navigator.push(
    MaterialPageRoute<void>(
      builder: (_) =>
          StudentDetailsScreen(student: student, className: className),
    ),
  );

  /// e.g. "+ 6 0 1 2 3", so screen readers say a phone number digit by
  /// digit instead of as one large number.
  static String spokenDigits(String phone) =>
      phone.replaceAll(' ', '').split('').join(' ');

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final guardian = student.guardianName.trim();
    final phone = student.guardianPhone.trim();
    return Scaffold(
      appBar: const SectionAppBar(title: 'Student details'),
      body: ListView(
        key: const Key('student-details-scroll'),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          8,
          AppSpacing.screen,
          AppSpacing.section,
        ),
        children: [
          Semantics(
            header: true,
            child: Text(student.name, style: text.headlineSmall),
          ),
          const SizedBox(height: 4),
          Text(
            className,
            semanticsLabel: 'Class $className',
            style: text.bodyLarge?.copyWith(color: AppColors.navyMuted),
          ),
          const SizedBox(height: AppSpacing.section * 1.5),
          const SectionHeading('Emergency contact'),
          InfoLine(
            label: 'Guardian',
            value: guardian.isEmpty ? notRecorded : guardian,
          ),
          InfoLine(
            label: 'Phone',
            value: phone.isEmpty ? notRecorded : phone,
            valueSemantics: phone.isEmpty ? null : spokenDigits(phone),
          ),
        ],
      ),
    );
  }
}
