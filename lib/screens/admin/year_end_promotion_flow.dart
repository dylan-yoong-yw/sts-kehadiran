import 'package:flutter/material.dart';

import '../../services/year_end_promotion_service.dart';
import '../../widgets/confirmation_dialog.dart';

Future<void> runYearEndPromotionFlow({
  required BuildContext context,
  required YearEndPromotionService service,
  required bool isAdmin,
  required int closingYear, // e.g. 2026
}) async {
  // Hard UI guard (backed by Firestore Security Rules below)
  if (!isAdmin) return;

  final plan = await service.buildDryRunPlan(closingYear: closingYear);
  if (!context.mounted) return;

  if (plan.alreadyPromoted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Year $closingYear has already been promoted.')),
    );
    return;
  }

  if (plan.missingTargetClasses.isNotEmpty) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Missing Target Classes'),
        content: Text(
          'Create these destination classes first before transferring:\n'
          '${plan.missingTargetClasses.join(', ')}',
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kNoRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
    return;
  }

  // Step 1: Preview summary
  final step1 = await showConfirmationDialog(
    context: context,
    title: 'Step 1 of 3: Preview Transfer ($closingYear → ${closingYear + 1})',
    message:
        'Please verify the student counts below:\n\n'
        '• Form 1 → Form 2: ${plan.formCounts[1] ?? 0} students\n'
        '• Form 2 → Form 3: ${plan.formCounts[2] ?? 0} students\n'
        '• Form 3 → Form 4: ${plan.formCounts[3] ?? 0} students\n'
        '• Form 4 → Form 5: ${plan.formCounts[4] ?? 0} students\n'
        '• Form 5 → Past Students (Year $closingYear): '
        '${plan.formCounts[5] ?? 0} students\n'
        '• Form 1 next year: Empty (0 students)\n\n'
        'Proceed to the next confirmation?',
    yesLabel: 'Yes, Continue',
    noLabel: 'No, Cancel',
  );
  if (!step1 || !context.mounted) return;

  // Step 2: High-impact warning
  final step2 = await showConfirmationDialog(
    context: context,
    title: 'Step 2 of 3: Are You Sure?',
    message:
        'This will move ALL ${plan.totalStudents} active students '
        'across the entire school at once.\n\n'
        'Form 5 students will be archived as "Past Student — Year $closingYear", '
        'and all Form 1 classes will become empty.\n\n'
        'An Undo option will remain available until new-year intake begins.',
    yesLabel: 'Yes, I Understand',
    noLabel: 'No, Cancel',
  );
  if (!step2 || !context.mounted) return;

  // Step 3: Typed confirmation to prevent misclicking
  final step3 = await showConfirmationDialog(
    context: context,
    title: 'Step 3 of 3: Final Approval',
    message: 'Confirm transferring all ${plan.totalStudents} students now?',
    requiredConfirmationText: closingYear.toString(),
    yesLabel: 'Yes, Transfer All',
    noLabel: 'No, Abort',
  );
  if (!step3 || !context.mounted) return;

  await service.executePromotion(plan);
  if (!context.mounted) return;

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        'Year-end transfer complete. Form 5 archived as Year $closingYear.',
      ),
    ),
  );
}
