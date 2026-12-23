import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/user_profile.dart';
import '../shared/contact_parents_screen.dart';
import 'monthly_summary_screen.dart';
import 'students_screen.dart';
import '../../core/theme.dart';
import '../../data/mock_schedule.dart';
import '../../models/attendance_register.dart';
import '../../models/class_attendance.dart';
import '../../models/lesson.dart';
import '../../models/school_class.dart';
import '../../services/my_classes_service.dart';
import '../../services/register_service.dart';
import '../../widgets/attendance_widgets.dart';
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
    required this.onTakeAttendance,
    this.onOpenClasses,
  });

  final String teacherName;
  final DateTime now;

  /// Opens the Attendance tab, where the teacher picks a class and takes
  /// its register.
  final VoidCallback onTakeAttendance;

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
                      _TodayAttendance(
                        now: now,
                        onTakeAttendance: onTakeAttendance,
                      ),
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
                gap,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The rows of Today's Attendance: the teacher's classes
/// ([MyClassesService]), each with whether today's register has been
/// submitted ([RegisterService]), then Take Attendance. Both update live,
/// so a class an admin assigns, or a register just submitted, shows at once.
class _TodayAttendance extends StatefulWidget {
  const _TodayAttendance({required this.now, required this.onTakeAttendance});

  final DateTime now;
  final VoidCallback onTakeAttendance;

  @override
  State<_TodayAttendance> createState() => _TodayAttendanceState();
}

class _TodayAttendanceState extends State<_TodayAttendance> {
  late Stream<List<SchoolClass>> _classes = _watchClasses();

  Stream<List<SchoolClass>> _watchClasses() =>
      context.read<MyClassesService>().watchMyClasses();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SchoolClass>>(
    stream: _classes,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return LoadError(
          message: 'Couldn’t load your classes.',
          onRetry: () => setState(() => _classes = _watchClasses()),
        );
      }
      final mine = snapshot.data;
      if (mine == null) {
        return const LoadingIndicator(label: 'Loading your classes');
      }
      if (mine.isEmpty) return const _NoClassesMessage();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final schoolClass in mine)
            _ClassStatusRow(
              key: ValueKey(schoolClass.id),
              schoolClass: schoolClass,
              day: widget.now,
            ),
          const SizedBox(height: 12),
          GradientButton(
            onPressed: widget.onTakeAttendance,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text('Take Attendance', textAlign: TextAlign.center),
                ),
                SizedBox(width: 8),
                Icon(Icons.north_east, size: 22),
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// One class in Today's Attendance: "Submitted" once its register for
/// [day] exists, "Not taken" until then.
class _ClassStatusRow extends StatefulWidget {
  const _ClassStatusRow({
    super.key,
    required this.schoolClass,
    required this.day,
  });

  final SchoolClass schoolClass;
  final DateTime day;

  @override
  State<_ClassStatusRow> createState() => _ClassStatusRowState();
}

class _ClassStatusRowState extends State<_ClassStatusRow> {
  late Stream<AttendanceRegister?> _register = _watchRegister();

  Stream<AttendanceRegister?> _watchRegister() => context
      .read<RegisterService>()
      .watchRegister(widget.schoolClass.id, widget.day);

  @override
  void didUpdateWidget(_ClassStatusRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new day (the app left open overnight) has a register of its own.
    if (!DateUtils.isSameDay(oldWidget.day, widget.day)) {
      _register = _watchRegister();
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<AttendanceRegister?>(
    stream: _register,
    builder: (context, snapshot) => ClassAttendanceRow(
      attendance: ClassAttendance(
        className: widget.schoolClass.name,
        // Unknown (no chip) while loading or if the register can't be read;
        // the Attendance tab shows the error when the teacher opens it.
        status:
            snapshot.hasError ||
                snapshot.connectionState == ConnectionState.waiting
            ? null
            : snapshot.data == null
            ? ClassSubmissionStatus.notTaken
            : ClassSubmissionStatus.submitted,
      ),
    ),
  );
}

/// Today's Attendance for a teacher who is class teacher of no class yet
/// (FR-01).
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
