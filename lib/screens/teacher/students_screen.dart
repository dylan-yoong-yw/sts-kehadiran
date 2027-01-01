import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/school_class.dart';
import '../../models/student.dart';
import '../../services/my_classes_service.dart';
import '../../services/student_service.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/class_dropdown.dart';
import '../../widgets/section_app_bar.dart';
import '../../widgets/student_form_dialog.dart';
import '../../widgets/student_list.dart';
import '../shared/student_details_screen.dart';

/// The teacher's roster, grouped A–Z, with the student maintenance actions
/// already supported by [StudentService].
class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  late Stream<List<SchoolClass>> _classesStream;
  StreamSubscription<List<Student>>? _studentsSubscription;
  List<SchoolClass>? _classes;
  List<Student>? _students;
  String? _classId;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _classesStream = context.read<MyClassesService>().watchMyClasses();
  }

  @override
  void dispose() {
    _studentsSubscription?.cancel();
    super.dispose();
  }

  SchoolClass? get _selected {
    for (final schoolClass in _classes ?? const <SchoolClass>[]) {
      if (schoolClass.id == _classId) return schoolClass;
    }
    return null;
  }

  void _watchClass(String id) {
    _studentsSubscription?.cancel();
    setState(() {
      _classId = id;
      _students = null;
      _error = null;
    });
    _studentsSubscription = context
        .read<StudentService>()
        .watchStudents(id)
        .listen(
          (value) {
            if (mounted) setState(() => _students = value);
          },
          onError: (Object error) {
            if (mounted) setState(() => _error = error);
          },
        );
  }

  /// Keeps the roster on one of the teacher's classes: the first, when none
  /// is chosen yet or an admin removed the chosen one; none (hiding "Add
  /// student") once the teacher has no classes left.
  void _selectAvailableClass() {
    if (!mounted || _selected != null) return;
    final first = _classes?.firstOrNull;
    if (first != null) {
      _watchClass(first.id);
    } else if (_classId != null) {
      _studentsSubscription?.cancel();
      _studentsSubscription = null;
      setState(() {
        _classId = null;
        _students = null;
        _error = null;
      });
    }
  }

  Future<void> _editStudent({Student? student}) async {
    final schoolClass = _selected;
    if (schoolClass == null) return;
    final service = context.read<StudentService>();
    final saved = await StudentFormDialog.show(
      context,
      student: student,
      onSave: (values) async {
        if (student == null) {
          await service.addStudent(
            schoolClass.id,
            name: values.name,
            guardianName: values.guardianName,
            guardianPhone: values.guardianPhone,
          );
        } else {
          await service.updateStudent(
            student.id,
            name: values.name,
            guardianName: values.guardianName,
            guardianPhone: values.guardianPhone,
          );
        }
      },
    );
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Student saved.')));
    }
  }

  void _open(Student student, SchoolClass schoolClass) {
    final service = context.read<StudentService>();
    StudentDetailsScreen.open(
      Navigator.of(context),
      student: student,
      className: schoolClass.name,
      onEdit: (values) => service.updateStudent(
        student.id,
        name: values.name,
        guardianName: values.guardianName,
        guardianPhone: values.guardianPhone,
      ),
    );
  }

  Future<void> _archive(Student student) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Archive student?'),
        content: Text(
          '${student.name} will no longer appear in new attendance registers.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      await context.read<StudentService>().archiveStudent(student.id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Student archived.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not archive student: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Students'),
    floatingActionButton: _selected == null
        ? null
        : FloatingActionButton.extended(
            onPressed: () => _editStudent(),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Add student'),
          ),
    body: StreamBuilder<List<SchoolClass>>(
      stream: _classesStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return LoadError(
            message: 'Couldn’t load your classes.',
            onRetry: () => setState(
              () => _classesStream = context
                  .read<MyClassesService>()
                  .watchMyClasses(),
            ),
          );
        }
        final classes = snapshot.data;
        if (classes == null) {
          return const LoadingIndicator(label: 'Loading classes');
        }
        _classes = classes;
        final schoolClass = _selected;
        // Nothing chosen yet, or an admin removed the chosen class.
        if (schoolClass == null && (_classId != null || classes.isNotEmpty)) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _selectAvailableClass(),
          );
        }
        if (classes.isEmpty) {
          return const Center(child: Text('No classes assigned yet.'));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
              child: ClassDropdown(
                classes: classes,
                // Null for the frame before a removed class is replaced: the
                // dropdown has no item for it.
                selectedId: schoolClass?.id,
                onChanged: _watchClass,
              ),
            ),
            Expanded(
              child: schoolClass == null
                  ? const SizedBox.shrink()
                  : _roster(schoolClass),
            ),
          ],
        );
      },
    ),
  );

  Widget _roster(SchoolClass schoolClass) {
    if (_error != null) {
      return LoadError(
        message: 'Couldn’t load students for ${schoolClass.name}.',
        onRetry: () => _watchClass(schoolClass.id),
      );
    }
    final students = _students;
    if (students == null) {
      return const LoadingIndicator(label: 'Loading students');
    }
    if (students.isEmpty) {
      return const Center(child: Text('No students in this class yet.'));
    }
    final orderedStudents = [
      for (final group in groupStudentsByInitial(students)) ...group.students,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 90),
      children: [
        Text(
          'Students  ·  ${studentCount(students.length)}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        for (final (index, student) in orderedStudents.indexed)
          Dismissible(
            key: ValueKey(student.id),
            direction: DismissDirection.endToStart,
            background: Container(
              color: Theme.of(context).colorScheme.error,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 20),
              child: Icon(
                Icons.archive_outlined,
                color: Theme.of(context).colorScheme.onError,
              ),
            ),
            confirmDismiss: (_) async {
              await _archive(student);
              return false;
            },
            child: Material(
              color: _studentRowColor(context, index),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(student.name),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(student, schoolClass),
                onLongPress: () => showModalBottomSheet<void>(
                  context: context,
                  builder: (context) => SafeArea(
                    child: Wrap(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.edit_outlined),
                          title: const Text('Edit student'),
                          onTap: () {
                            Navigator.pop(context);
                            _editStudent(student: student);
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.archive_outlined),
                          title: const Text('Archive student'),
                          onTap: () {
                            Navigator.pop(context);
                            _archive(student);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Color _studentRowColor(BuildContext context, int index) {
    return index.isEven ? AppColors.cardTint : AppColors.background;
  }
}
