import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/school_class.dart';
import '../../models/student.dart';
import '../../models/user_profile.dart';
import '../../services/class_service.dart';
import '../../services/my_classes_service.dart';
import '../../services/student_service.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/class_dropdown.dart';
import '../../widgets/copyable_phone_text.dart';
import '../../widgets/section_app_bar.dart';

/// Shared Contact Parents directory: shows active students and their parent
/// phone number only (no guardian name or edit actions).
///
/// Admins see all classes through [ClassService]; teachers see only their
/// homeroom classes through [MyClassesService] and [StudentService], matching
/// firestore.rules.
class ContactParentsScreen extends StatefulWidget {
  const ContactParentsScreen({super.key, required this.role});

  static const title = 'Contact Parents';

  final UserRole role;

  static Future<void> open(BuildContext context, {required UserRole role}) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ContactParentsScreen(role: role),
        ),
      );

  @override
  State<ContactParentsScreen> createState() => _ContactParentsScreenState();
}

class _ContactParentsScreenState extends State<ContactParentsScreen> {
  StreamSubscription<List<SchoolClass>>? _classesSub;
  StreamSubscription<List<Student>>? _studentsSub;
  List<SchoolClass>? _classes;
  List<Student>? _students;
  String? _classId;
  Object? _classesError;
  Object? _studentsError;

  bool get _isAdmin => widget.role == UserRole.admin;

  @override
  void initState() {
    super.initState();
    _listenToClasses();
  }

  @override
  void dispose() {
    _classesSub?.cancel();
    _studentsSub?.cancel();
    super.dispose();
  }

  void _listenToClasses() {
    _classesSub?.cancel();
    final stream = _isAdmin
        ? context.read<ClassService>().watchClasses()
        : context.read<MyClassesService>().watchMyClasses();
    _classesSub = stream.listen(
      _onClasses,
      onError: (Object error) {
        debugPrint('Could not load classes: $error');
        if (mounted) setState(() => _classesError = error);
      },
    );
  }

  void _onClasses(List<SchoolClass> classes) {
    if (!mounted) return;
    final currentId = _classId;
    final nextId = classes.any((c) => c.id == currentId)
        ? currentId
        : classes.isEmpty
        ? null
        : classes.first.id;
    final classChanged = nextId != currentId;

    setState(() {
      _classes = classes;
      _classesError = null;
      _classId = nextId;
      if (classChanged) {
        _students = null;
        _studentsError = null;
      }
    });

    if (nextId == null) {
      _studentsSub?.cancel();
      _studentsSub = null;
    } else if (classChanged || _studentsSub == null) {
      _listenToStudents(nextId);
    }
  }

  void _listenToStudents(String classId) {
    _studentsSub?.cancel();
    final stream = _isAdmin
        ? context.read<ClassService>().watchStudents(classId)
        : context.read<StudentService>().watchStudents(classId);
    _studentsSub = stream.listen(
      (students) {
        if (!mounted || classId != _classId) return;
        // ClassService returns archived students too; keep active only.
        final active = students
            .where((s) => s.status == StudentStatus.active)
            .toList();
        setState(() {
          _students = active;
          _studentsError = null;
        });
      },
      onError: (Object error) {
        debugPrint('Could not load students: $error');
        if (!mounted || classId != _classId) return;
        setState(() => _studentsError = error);
      },
    );
  }

  void _retryClasses() {
    _studentsSub?.cancel();
    _studentsSub = null;
    setState(() {
      _classes = null;
      _students = null;
      _classId = null;
      _classesError = null;
      _studentsError = null;
    });
    _listenToClasses();
  }

  void _retryStudents() {
    final classId = _classId;
    if (classId == null) return;
    setState(() {
      _students = null;
      _studentsError = null;
    });
    _listenToStudents(classId);
  }

  void _selectClass(String classId) {
    if (classId == _classId) return;
    setState(() {
      _classId = classId;
      _students = null;
      _studentsError = null;
    });
    _listenToStudents(classId);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: ContactParentsScreen.title),
    body: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: _buildBody(),
      ),
    ),
  );

  Widget _buildBody() {
    if (_classesError != null) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: LoadError(
          message: 'Couldn’t load classes.',
          onRetry: _retryClasses,
        ),
      );
    }
    final classes = _classes;
    if (classes == null) {
      return const LoadingIndicator(label: 'Loading classes');
    }
    if (classes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: EmptyMessage(
          icon: Icons.groups_outlined,
          message: _isAdmin
              ? 'No classes available yet.'
              : 'No classes assigned yet.',
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.screen,
            AppSpacing.screen,
            12,
          ),
          child: ClassDropdown(
            classes: classes,
            selectedId: _classId,
            onChanged: _selectClass,
          ),
        ),
        Expanded(child: _buildStudentList()),
      ],
    );
  }

  Widget _buildStudentList() {
    if (_studentsError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        child: LoadError(
          message: 'Couldn’t load students.',
          onRetry: _retryStudents,
        ),
      );
    }
    final students = _students;
    if (students == null) {
      return const LoadingIndicator(label: 'Loading students');
    }
    if (students.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        child: EmptyMessage(
          icon: Icons.groups_outlined,
          message: 'No active students in this class.',
        ),
      );
    }

    return ListView.separated(
      key: const Key('contact-parents-list'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        AppSpacing.section,
      ),
      itemCount: students.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) => _ParentPhoneCard(
        key: Key('contact-student-${students[index].id}'),
        student: students[index],
      ),
    );
  }
}

class _ParentPhoneCard extends StatelessWidget {
  const _ParentPhoneCard({super.key, required this.student});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final phone = student.guardianPhone.trim();

    return Card(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              student.name,
              style: text.titleSmall?.copyWith(color: AppColors.navy),
            ),
            const SizedBox(height: 6),
            if (phone.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.phone_outlined,
                    size: 18,
                    color: AppColors.navyMuted,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: CopyablePhoneText(
                      phone: phone,
                      onCopied: () {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            const SnackBar(
                              content: Text('Parent phone copied.'),
                            ),
                          );
                      },
                    ),
                  ),
                ],
              )
            else
              Text(
                'No phone number',
                style: text.bodyMedium?.copyWith(color: AppColors.navyMuted),
              ),
          ],
        ),
      ),
    );
  }
}
