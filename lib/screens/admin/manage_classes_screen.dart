import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../models/school_class.dart';
import '../../services/class_service.dart';
import '../../services/save_result.dart';
import '../../services/school_admin_service.dart';
import '../../services/teacher_exceptions.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/section_app_bar.dart';
import '../../widgets/student_list.dart';
import 'class_detail_screen.dart';
import 'class_teacher_common.dart';
import 'teachers_and_classes_data.dart';

/// Manage Classes (FR-02, admin side): every class with its class teacher
/// and number of active students, adding a class and renaming one. A
/// class opens [ClassDetailScreen], where its students are managed and a
/// class added by mistake can be deleted.
class ManageClassesScreen extends StatefulWidget {
  const ManageClassesScreen({super.key});

  /// Opens the screen on [navigator].
  static Future<void> open(NavigatorState navigator) => navigator.push(
    MaterialPageRoute<void>(builder: (_) => const ManageClassesScreen()),
  );

  /// The screen as a page that shows at once instead of sliding in, for
  /// opening it together with its tab. Closing it slides as usual.
  static Route<void> instantRoute() =>
      _InstantPageRoute(builder: (_) => const ManageClassesScreen());

  @override
  State<ManageClassesScreen> createState() => _ManageClassesScreenState();
}

/// A page with no opening animation.
class _InstantPageRoute extends MaterialPageRoute<void> {
  _InstantPageRoute({required super.builder});

  @override
  Duration get transitionDuration => Duration.zero;
}

class _ManageClassesScreenState extends State<ManageClassesScreen>
    with TeachersAndClassesData {
  StreamSubscription<Map<String, int>>? _countsSub;

  /// Active students per class ID; null until loaded, or if they could not
  /// be loaded, when the rows simply leave the number out.
  Map<String, int>? _counts;

  @override
  void initState() {
    super.initState();
    _countsSub = context.read<ClassService>().watchActiveStudentCounts().listen(
      (value) {
        if (mounted) setState(() => _counts = value);
      },
      onError: (Object error) =>
          debugPrint('Could not count active students: $error'),
    );
  }

  @override
  void dispose() {
    _countsSub?.cancel();
    super.dispose();
  }

  /// Asks for a name and adds the class, or renames [schoolClass].
  Future<void> _editClass([SchoolClass? schoolClass]) async {
    final admin = context.read<SchoolAdminService>();
    final messenger = ScaffoldMessenger.of(context);
    final result = await showDialog<SaveResult>(
      context: context,
      builder: (_) => ClassNameDialog(
        schoolClass: schoolClass,
        isTaken: (name) => isClassNameTaken(
          name,
          classes ?? const [],
          exceptId: schoolClass?.id,
        ),
        onSave: (name) async => schoolClass == null
            ? (await admin.addClass(name)).result
            : await admin.renameClass(schoolClass.id, name),
      ),
    );
    if (result == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          savedMessage(
            result,
            sent: schoolClass == null ? 'Class added.' : 'Class renamed.',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Manage Classes'),
    body: loadingOrError() ?? _body(),
  );

  Widget _body() {
    final classes = this.classes!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            key: const Key('manage-classes-list'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              // The first row adds its own 10 above the name: 24 in all, as on
              // the other Classes pages.
              14,
              AppSpacing.screen,
              AppSpacing.section,
            ),
            children: [
              if (classes.isEmpty)
                const EmptyMessage(
                  key: Key('no-classes'),
                  icon: Icons.info_outline_rounded,
                  message: 'No classes yet. Add your first class.',
                )
              else
                for (final (i, schoolClass) in classes.indexed) ...[
                  if (i > 0) const Divider(),
                  _ClassRow(
                    key: Key('class-${schoolClass.id}'),
                    schoolClass: schoolClass,
                    teacher: classTeacherOf(schoolClass),
                    activeStudents: _counts == null
                        ? null
                        : _counts![schoolClass.id] ?? 0,
                    onOpen: () => ClassDetailScreen.open(
                      Navigator.of(context),
                      classId: schoolClass.id,
                    ),
                    onRename: () => _editClass(schoolClass),
                  ),
                ],
            ],
          ),
        ),
        ClassTeacherFooter(
          buttonKey: const Key('add-class'),
          label: 'Add class',
          saving: false,
          onPressed: _editClass,
        ),
      ],
    );
  }
}

/// A class: its name, class teacher and number of active students, opening
/// the class when it or its ">" button is tapped, with a button to rename it.
class _ClassRow extends StatelessWidget {
  const _ClassRow({
    super.key,
    required this.schoolClass,
    required this.teacher,
    required this.activeStudents,
    required this.onOpen,
    required this.onRename,
  });

  final SchoolClass schoolClass;

  /// e.g. "Class teacher: Mr. Ali", or "No class teacher".
  final String teacher;

  /// Null while not known.
  final int? activeStudents;
  final VoidCallback onOpen;
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodyMedium?.copyWith(color: AppColors.navyMuted);
    final count = activeStudents;
    final details = [teacher, if (count != null) studentCount(count)];
    return Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            button: true,
            label: '${schoolClass.name}, ${details.join(', ')}, open class',
            onTap: onOpen,
            excludeSemantics: true,
            child: InkWell(
              onTap: onOpen,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(schoolClass.name, style: text.titleSmall),
                      const SizedBox(height: 2),
                      for (final line in details) Text(line, style: muted),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        IconButton(
          key: Key('rename-${schoolClass.id}'),
          tooltip: 'Rename ${schoolClass.name}',
          onPressed: onRename,
          icon: Icon(Icons.edit_outlined, color: AppColors.navyMuted),
        ),
        IconButton(
          key: Key('open-${schoolClass.id}'),
          tooltip: 'Open ${schoolClass.name}',
          onPressed: onOpen,
          icon: Icon(Icons.chevron_right_rounded, color: AppColors.navyMuted),
        ),
      ],
    );
  }
}

/// Asks for a class name, to add a class or rename [schoolClass]. Checks
/// the name as typed, then [onSave] saves it; a name the service refuses
/// (e.g. just taken by another admin) shows under the field. Pops with the
/// [SaveResult] once saved.
class ClassNameDialog extends StatefulWidget {
  const ClassNameDialog({
    super.key,
    this.schoolClass,
    required this.isTaken,
    required this.onSave,
  });

  /// The class to rename; null to add one.
  final SchoolClass? schoolClass;

  /// Whether another class already has the name.
  final bool Function(String name) isTaken;

  final Future<SaveResult> Function(String name) onSave;

  @override
  State<ClassNameDialog> createState() => _ClassNameDialogState();
}

class _ClassNameDialogState extends State<ClassNameDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.schoolClass?.name);
  bool _saving = false;

  /// Why the service refused the name; cleared when it is changed.
  String? _refused;

  bool get _adding => widget.schoolClass == null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? _validate(String? value) =>
      _refused ??
      validateClassName(value) ??
      (widget.isTaken(value!) ? ClassNameProblem.duplicate.message : null);

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final result = await widget.onSave(_name.text);
      if (mounted) Navigator.pop(context, result);
      return;
    } on ClassValidationException catch (error) {
      _refused = error.message;
    } on TeacherDataException catch (error) {
      _showError(error.message);
    } catch (error) {
      debugPrint('Could not save the class: $error');
      _showError(couldNotSaveMessage);
    }
    if (!mounted) return;
    setState(() => _saving = false);
    _form.currentState!.validate();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_adding ? 'Add class' : 'Rename class'),
    content: Form(
      key: _form,
      child: SingleChildScrollView(
        child: TextFormField(
          key: const Key('class-name-field'),
          controller: _name,
          autofocus: true,
          enabled: !_saving,
          // The counter shows the limit; a longer name is refused by the
          // validator with a message rather than cut short.
          maxLength: maxClassNameLength,
          maxLengthEnforcement: MaxLengthEnforcement.none,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Class name',
            hintText: 'e.g. 5 Bijak',
          ),
          onChanged: (_) => _refused = null,
          onFieldSubmitted: (_) => _saving ? null : _save(),
          validator: _validate,
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('class-name-save'),
        onPressed: _saving ? null : _save,
        child: _saving
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  semanticsLabel: 'Saving',
                ),
              )
            : Text(_adding ? 'Add' : 'Save'),
      ),
    ],
  );
}
