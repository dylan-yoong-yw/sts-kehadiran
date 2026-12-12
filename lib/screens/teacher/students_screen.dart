import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/school_class.dart';
import '../../models/student.dart';
import '../../services/my_classes_service.dart';
import '../../services/student_service.dart';
import '../../widgets/attendance_widgets.dart';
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

  Future<void> _editStudent({Student? student}) async {
    final schoolClass = _selected;
    if (schoolClass == null) return;
    final form = GlobalKey<FormState>();
    final name = TextEditingController(text: student?.name ?? '');
    final guardian = TextEditingController(text: student?.guardianName ?? '');
    final phone = TextEditingController(text: student?.guardianPhone ?? '');
    final address = TextEditingController(text: student?.homeAddress ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(student == null ? 'Add student' : 'Edit student'),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Student name'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter the student name.'
                      : null,
                ),
                TextFormField(
                  controller: guardian,
                  decoration: const InputDecoration(
                    labelText: 'Parent / guardian',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter a parent or guardian.'
                      : null,
                ),
                TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Emergency phone',
                    hintText: '012-345 6789',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter a phone number.'
                      : null,
                ),
                TextFormField(
                  controller: address,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Home address'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!form.currentState!.validate()) return;
              try {
                final service = context.read<StudentService>();
                if (student == null) {
                  await service.addStudent(
                    schoolClass.id,
                    name: name.text,
                    guardianName: guardian.text,
                    guardianPhone: phone.text,
                    homeAddress: address.text,
                  );
                } else {
                  await service.updateStudent(
                    student.id,
                    name: name.text,
                    guardianName: guardian.text,
                    guardianPhone: phone.text,
                    homeAddress: address.text,
                  );
                }
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
              } catch (error) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text('Could not save student: $error')),
                  );
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    guardian.dispose();
    phone.dispose();
    address.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Student saved.')));
    }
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
    appBar: AppBar(title: const Text('Student Management')),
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
        if (classes.isEmpty) {
          return const Center(child: Text('No classes assigned yet.'));
        }
        if (_classId == null || !classes.any((c) => c.id == _classId)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _classId == null && classes.isNotEmpty) {
              _watchClass(classes.first.id);
            }
          });
        }
        final schoolClass = _selected;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(
                children: [
                  const Text(
                    'Class',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _classId,
                      decoration: const InputDecoration(
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final c in classes)
                          DropdownMenuItem(value: c.id, child: Text(c.name)),
                      ],
                      onChanged: (id) {
                        if (id != null && id != _classId) _watchClass(id);
                      },
                    ),
                  ),
                ],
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
    final groups = groupStudentsByInitial(students);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 90),
      children: [
        Text(
          'Students  ·  ${studentCount(students.length)}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        for (final group in groups) ...[
          LetterHeading(group.letter),
          for (final student in group.students)
            Dismissible(
              key: ValueKey(student.id),
              direction: DismissDirection.endToStart,
              background: Container(
                color: Colors.red,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                child: const Icon(Icons.archive_outlined, color: Colors.white),
              ),
              confirmDismiss: (_) async {
                await _archive(student);
                return false;
              },
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(student.name),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => StudentDetailsScreen(
                      student: student,
                      className: schoolClass.name,
                    ),
                  ),
                ),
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
        ],
      ],
    );
  }
}
