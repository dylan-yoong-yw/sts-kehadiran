import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/school_class.dart';
import '../../models/student.dart';
import '../../services/my_classes_service.dart';
import '../../services/student_service.dart';
import '../../widgets/attendance_widgets.dart';
import '../shared/settings/settings_page.dart';

/// Profile → Homeroom Class (teachers only): the classes the teacher is
/// class teacher of, with how many active students each has. Read only:
/// only an admin assigns class teachers (firestore.rules).
///
/// Reads through [MyClassesService] and [StudentService], whose queries ask
/// for the teacher's own classes only, as firestore.rules requires of a
/// teacher. (Listing every class is for admins.)
class HomeroomClassScreen extends StatefulWidget {
  const HomeroomClassScreen({super.key});

  static const title = 'Homeroom Class';

  @override
  State<HomeroomClassScreen> createState() => _HomeroomClassScreenState();
}

class _HomeroomClassScreenState extends State<HomeroomClassScreen> {
  late Stream<List<SchoolClass>> _classes;

  @override
  void initState() {
    super.initState();
    _classes = context.read<MyClassesService>().watchMyClasses();
  }

  void _retry() => setState(
    () => _classes = context.read<MyClassesService>().watchMyClasses(),
  );

  @override
  Widget build(BuildContext context) => SettingsPage(
    title: HomeroomClassScreen.title,
    children: [
      StreamBuilder<List<SchoolClass>>(
        stream: _classes,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return LoadError(
              message: 'Couldn’t load your classes.',
              onRetry: _retry,
            );
          }
          final mine = snapshot.data;
          if (mine == null) {
            return const LoadingIndicator(label: 'Loading your classes');
          }
          if (mine.isEmpty) {
            return const SettingsCard(child: Text('No classes assigned yet.'));
          }
          return Column(
            children: [
              for (final schoolClass in mine) ...[
                _ClassCard(
                  key: ValueKey(schoolClass.id),
                  schoolClass: schoolClass,
                ),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
      const SettingsNote(
        'Class assignments are made by the school administrator. Ask them '
        'if a class is missing or should be removed.',
        icon: Icons.lock_outline_rounded,
      ),
    ],
  );
}

/// One class: its name and number of active students.
class _ClassCard extends StatefulWidget {
  const _ClassCard({super.key, required this.schoolClass});

  final SchoolClass schoolClass;

  @override
  State<_ClassCard> createState() => _ClassCardState();
}

class _ClassCardState extends State<_ClassCard> {
  // Active students only (the default).
  late final Stream<List<Student>> _students = context
      .read<StudentService>()
      .watchStudents(widget.schoolClass.id);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SettingsCard(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.blueTint,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.class_rounded, color: AppColors.blue),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.schoolClass.name,
                  style: text.titleSmall?.copyWith(color: AppColors.navy),
                ),
                const SizedBox(height: 2),
                StreamBuilder<List<Student>>(
                  stream: _students,
                  builder: (context, snapshot) => Text(
                    switch (snapshot.data?.length) {
                      null when snapshot.hasError => 'Students unavailable',
                      null => 'Counting students…',
                      1 => '1 student',
                      final n => '$n students',
                    },
                    style: text.bodyMedium?.copyWith(
                      color: AppColors.navyMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
