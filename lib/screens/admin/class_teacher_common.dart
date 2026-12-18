import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../services/teacher_service.dart';
import '../../widgets/gradient_button.dart';
import 'teachers_and_classes_data.dart';

/// Shown when an admin's change fails for a reason they cannot fix.
const couldNotSaveMessage =
    'Couldn’t save. Check your connection and try again.';

/// What the class teacher screens share (FR-01), on top of the teachers
/// and classes ([TeachersAndClassesData]): the confirm dialog, and saving
/// with a snackbar.
mixin ClassTeacherData<T extends StatefulWidget> on TeachersAndClassesData<T> {
  /// While an assignment is being saved.
  bool saving = false;

  /// Asks before saving; true when the admin confirms. [destructive] shows
  /// the confirm button in the error colours.
  Future<bool> confirm({
    required String title,
    required String message,
    required String action,
    bool destructive = false,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: destructive ? destructiveButtonStyle(context) : null,
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  /// Runs [write], then shows [done] and calls [reset]; on failure, says
  /// why and keeps the form as it was.
  Future<void> save(
    Future<void> Function(TeacherService service) write, {
    required String done,
    required VoidCallback reset,
  }) async {
    final service = context.read<TeacherService>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => saving = true);
    try {
      await write(service);
      messenger.showSnackBar(SnackBar(content: Text(done)));
      if (mounted) setState(reset);
    } on AssignmentException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      debugPrint('Could not save the class teacher: $error');
      messenger.showSnackBar(
        const SnackBar(content: Text(couldNotSaveMessage)),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }
}

/// A filled button in the theme's error colours, for removing.
ButtonStyle destructiveButtonStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
    backgroundColor: scheme.error,
    foregroundColor: scheme.onError,
  );
}

/// The save button, with an optional [note] above it, kept above the
/// navigation bar.
class ClassTeacherFooter extends StatelessWidget {
  const ClassTeacherFooter({
    super.key,
    required this.buttonKey,
    required this.label,
    required this.saving,
    required this.onPressed,
    this.note,
    this.destructive = false,
  });

  final Key buttonKey;
  final String label;
  final bool saving;

  /// Null while the button is disabled.
  final VoidCallback? onPressed;
  final Widget? note;

  /// Shows the button in the theme's error colours.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final note = this.note;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screen,
          vertical: 12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (note != null) ...[note, const SizedBox(height: 12)],
            if (destructive)
              FilledButton(
                key: buttonKey,
                style: destructiveButtonStyle(context).merge(
                  FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(AppSizes.controlHeight),
                  ),
                ),
                onPressed: onPressed,
                child: saving
                    ? SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          semanticsLabel: 'Saving',
                          color: scheme.error,
                        ),
                      )
                    : Text(label),
              )
            else
              // The login screen's gradient button.
              GradientButton(
                buttonKey: buttonKey,
                label: label,
                busy: saving,
                busyLabel: 'Saving',
                onPressed: onPressed,
              ),
          ],
        ),
      ),
    );
  }
}

/// "Teacher not listed? Ask them to sign up in the app first.", in place
/// of the design's "Add Teacher" button: teachers create their own
/// accounts.
class SignUpNote extends StatelessWidget {
  const SignUpNote({super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(Icons.person_add_alt_rounded, color: AppColors.navyMuted),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          'Teacher not listed? Ask them to sign up in the app first.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: AppColors.navyMuted),
        ),
      ),
    ],
  );
}
