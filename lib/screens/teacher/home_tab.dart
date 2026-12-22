import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/user_profile.dart';
import '../shared/contact_parents_screen.dart';
import 'monthly_summary_screen.dart';
import 'students_screen.dart';
import '../../core/theme.dart';
import '../../data/mock_schedule.dart';
import '../../models/lesson.dart';
import '../../widgets/dashboard_widgets.dart';
import '../../widgets/fill_scroll_view.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/greeting_header.dart';
import '../../widgets/schedule_widgets.dart';
import '../../services/timetable_service.dart';
import '../../state/user_profile_controller.dart';

/// The teacher's home dashboard (the first tab of [TeacherShell]).
class HomeTab extends StatelessWidget {
  const HomeTab({
    super.key,
    required this.teacherName,
    required this.now,
    this.hasClasses = true,
    this.onOpenClasses,
  });

  final String teacherName;
  final DateTime now;

  /// When false, Today's Attendance says no classes are assigned yet and
  /// hides Take Attendance.
  final bool hasClasses;

  /// Switches to the Students tab in [TeacherShell] (falls back to pushing
  /// [StudentsScreen] if [HomeTab] is shown standalone).
  final VoidCallback? onOpenClasses;

  static void showNotImplemented(BuildContext context, String feature) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$feature: Not implemented yet.'),
          action: SnackBarAction(
            label: 'Dismiss',
            onPressed: () =>
                ScaffoldMessenger.of(context).hideCurrentSnackBar(),
          ),
        ),
      );
  }

  Future<void> _selectClass(BuildContext context) async {
    final selectedClass = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Select a class'),
        children: MockSchedule.classes
            .map(
              (item) => SimpleDialogOption(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                onPressed: () => Navigator.pop(context, item.className),
                child: ClassAttendanceRow(attendance: item),
              ),
            )
            .toList(),
      ),
    );
    if (selectedClass == null || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Attendance placeholder: $selectedClass'),
        content: const Text(
          'Not implemented yet. No attendance has been marked or saved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const gap = SizedBox(height: AppSpacing.section);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        // Quick Actions sit just above the navigation bar on tall phones
        // instead of leaving an empty band; shorter phones scroll.
        child: FillScrollView(
          scrollKey: const Key('dashboard-scroll'),
          sections: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                gap,
                const AppHeader(),
                gap,
                GreetingHeader(name: teacherName, now: now),
                const SizedBox(height: 20),
                DashboardCard(
                  color: AppColors.cardTint,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Today’s Attendance', style: text.titleMedium),
                      Text(
                        'Submit to the admin by '
                        '${Lesson.formatTime(MockSchedule.reportDeadline)} '
                        'AM',
                        style: text.bodySmall?.copyWith(
                          color: AppColors.navyMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (!hasClasses)
                        const _NoClassesMessage()
                      else ...[
                        for (final item in MockSchedule.classes)
                          ClassAttendanceRow(attendance: item),
                        const SizedBox(height: 12),
                        GradientButton(
                          onPressed: () => _selectClass(context),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  'Take Attendance',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              SizedBox(width: 8),
                              Icon(Icons.north_east, size: 22),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                gap,
                _TodayLessons(now: now),
                gap,
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Quick Actions', style: text.titleMedium),
                const SizedBox(height: 12),
                QuickActionsGrid(
                  actions: [
                    QuickAction(
                      icon: Icons.description,
                      label: 'View Reports',
                      onTap: () {
                        final uid = context.read<UserProfileController>().uid;
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                MonthlySummaryScreen(uid: uid, now: () => now),
                          ),
                        );
                      },
                    ),
                    QuickAction(
                      icon: Icons.contact_phone_rounded,
                      label: 'Contact Parents',
                      onTap: () => ContactParentsScreen.open(
                        context,
                        role: UserRole.teacher,
                      ),
                    ),
                    QuickAction(
                      icon: Icons.groups,
                      label: 'Manage Classes',
                      onTap:
                          onOpenClasses ??
                          () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const StudentsScreen(),
                            ),
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Sample classes and lessons',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(color: AppColors.navyMuted),
                ),
                gap,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Today's Attendance for a teacher whose `classIds` is empty (FR-01).
class _NoClassesMessage extends StatelessWidget {
  const _NoClassesMessage();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      key: const Key('no-classes'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: AppColors.navy),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No classes assigned yet', style: text.titleSmall),
                const SizedBox(height: 4),
                Text(
                  'Your school admin will assign your classes. They will '
                  'appear here once they have.',
                  style: text.bodyMedium?.copyWith(color: AppColors.navyMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The Next lesson card and Today's Schedule, from the teacher's timetable
/// ([TimetableService]) for today's weekday.
class _TodayLessons extends StatefulWidget {
  const _TodayLessons({required this.now});

  final DateTime now;

  @override
  State<_TodayLessons> createState() => _TodayLessonsState();
}

class _TodayLessonsState extends State<_TodayLessons> {
  late final Stream<List<Lesson>> _lessons = context
      .read<TimetableService>()
      .watchLessons(context.read<UserProfileController>().uid);

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Lesson>>(
    stream: _lessons,
    builder: (context, snapshot) {
      final text = Theme.of(context).textTheme;
      final now = widget.now;
      final lessons = sortByStart(
        (snapshot.data ?? const <Lesson>[]).where(
          (l) => l.weekday == now.weekday,
        ),
      );
      final upcoming = nextLesson(lessons, now);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NextLessonCard(lesson: upcoming, now: now),
          const SizedBox(height: AppSpacing.section),
          DashboardCard(
            color: AppColors.scheduleCard,
            padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text('Today’s Schedule', style: text.titleMedium),
                ),
                const SizedBox(height: 8),
                if (snapshot.hasData && lessons.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Text(
                      'No lessons today',
                      style: text.bodyLarge?.copyWith(
                        color: AppColors.navyMuted,
                      ),
                    ),
                  ),
                for (final (i, lesson) in lessons.indexed) ...[
                  if (i > 0) const SizedBox(height: 4),
                  LessonRow(
                    lesson: lesson,
                    highlighted: identical(lesson, upcoming),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );
}
