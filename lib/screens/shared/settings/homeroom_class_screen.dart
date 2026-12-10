import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme.dart';
import '../../../models/school_class.dart';
import '../../../models/student.dart';
import '../../../services/class_service.dart';
import '../../../state/user_profile_controller.dart';
import '../../../widgets/attendance_widgets.dart';
import 'settings_page.dart';

/// Profile → Homeroom Class (teachers only): the classes the teacher is
/// class teacher of, with how many active students each has. Read only:
/// only an admin assigns class teachers (firestore.rules).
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
    _classes = context.read<ClassService>().watchClasses();
  }

  void _retry() =>
      setState(() => _classes = context.read<ClassService>().watchClasses());

  @override
  Widget build(BuildContext context) {
    final classIds =
        context.watch<UserProfileController>().profile?.classIds ?? const [];
    return SettingsPage(
      title: HomeroomClassScreen.title,
      children: [
        if (classIds.isEmpty)
          const SettingsCard(child: Text('No classes assigned yet.'))
        else
          StreamBuilder<List<SchoolClass>>(
            stream: _classes,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return LoadError(
                  message: 'Couldn’t load your classes.',
                  onRetry: _retry,
                );
              }
              final all = snapshot.data;
              if (all == null) {
                return const LoadingIndicator(label: 'Loading your classes');
              }
              final byId = {for (final c in all) c.id: c};
              final mine =
                  [
                    for (final id in classIds)
                      byId[id] ?? SchoolClass(id: id, name: id),
                  ]..sort(
                    (a, b) =>
                        a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                  );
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
}

/// One class: its name and number of active students.
class _ClassCard extends StatefulWidget {
  const _ClassCard({super.key, required this.schoolClass});

  final SchoolClass schoolClass;

  @override
  State<_ClassCard> createState() => _ClassCardState();
}

class _ClassCardState extends State<_ClassCard> {
  late final Stream<List<Student>> _students = context
      .read<ClassService>()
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
                  builder: (context, snapshot) {
                    final students = snapshot.data;
                    final active = students
                        ?.where((s) => s.status == StudentStatus.active)
                        .length;
                    return Text(
                      switch (active) {
                        null when snapshot.hasError => 'Students unavailable',
                        null => 'Counting students…',
                        1 => '1 student',
                        final n => '$n students',
                      },
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.navyMuted,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
