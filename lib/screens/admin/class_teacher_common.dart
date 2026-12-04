import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/school_class.dart';
import '../../models/teacher.dart';
import '../../services/class_service.dart';
import '../../services/teacher_service.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/gradient_button.dart';

/// What the class teacher screens share (FR-01): teachers and classes
/// followed live, how they are named, the confirm dialog, and saving with a
/// snackbar.
mixin ClassTeacherData<T extends StatefulWidget> on State<T> {
  StreamSubscription<List<Teacher>>? _teachersSub;
  StreamSubscription<List<SchoolClass>>? _classesSub;

  /// The latest lists; null until loaded.
  List<Teacher>? teachers;
  List<SchoolClass>? classes;
  Object? _error;

  /// While an assignment is being saved.
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void dispose() {
    _teachersSub?.cancel();
    _classesSub?.cancel();
    super.dispose();
  }

  void _onError(Object error) {
    debugPrint('Could not load teachers or classes: $error');
    if (mounted) setState(() => _error = error);
  }

  void _listen() {
    _teachersSub?.cancel();
    _classesSub?.cancel();
    teachers = null;
    classes = null;
    _error = null;
    _teachersSub = context.read<TeacherService>().watchTeachers().listen(
      (value) => setState(() => teachers = value),
      onError: _onError,
    );
    _classesSub = context.read<ClassService>().watchClasses().listen(
      (value) => setState(() => classes = value),
      onError: _onError,
    );
  }

  /// The error or loading state while the lists are not ready; null once
  /// they are.
  Widget? loadingOrError() {
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: [
          LoadError(
            message: 'Couldn’t load teachers and classes.',
            onRetry: () => setState(_listen),
          ),
        ],
      );
    }
    if (teachers == null || classes == null) {
      return const LoadingIndicator(label: 'Loading teachers and classes');
    }
    return null;
  }

  Teacher? teacherById(String? uid) =>
      teachers?.where((t) => t.id == uid).firstOrNull;

  SchoolClass? classById(String? id) =>
      classes?.where((c) => c.id == id).firstOrNull;

  /// How a class's teacher is named; their uid is never shown.
  String teacherName(String uid) =>
      teacherById(uid)?.displayName ?? 'a teacher who is no longer listed';

  /// The names of the classes [uid] is class teacher of, leaving out
  /// [except].
  List<String> classNamesOf(String uid, {String? except}) => [
    for (final c in classes ?? const <SchoolClass>[])
      if (c.teacherId == uid && c.id != except) c.name,
  ];

  /// e.g. "4 Cemerlang, 5 Bijak", or "No classes".
  String classesOf(Teacher teacher) {
    final names = classNamesOf(teacher.id);
    return names.isEmpty ? 'No classes' : names.join(', ');
  }

  /// e.g. "Class teacher: Mr. Ali", or "No class teacher".
  String classTeacherOf(SchoolClass schoolClass) {
    final uid = schoolClass.teacherId;
    return uid == null
        ? 'No class teacher'
        : 'Class teacher: ${teacherName(uid)}';
  }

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
        const SnackBar(
          content: Text('Couldn’t save. Check your connection and try again.'),
        ),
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
      decoration: const BoxDecoration(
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
      const Icon(Icons.person_add_alt_rounded, color: AppColors.navyMuted),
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
