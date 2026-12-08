import 'package:flutter/material.dart';

import '../../core/date_format.dart';
import '../../core/theme.dart';
import '../../data/mock_schedule.dart';
import '../../models/lesson.dart';
import '../../widgets/dashboard_widgets.dart';
import 'home_tab.dart';

/// Sample week shown until timetables come from Firestore. Monday uses
/// [MockSchedule.lessons], the same lessons the Home tab shows.
const _sampleWeek = <int, List<Lesson>>{
  DateTime.monday: MockSchedule.lessons,
  DateTime.tuesday: [
    Lesson(
      subject: 'Mathematics',
      className: '4 Bijak',
      start: TimeOfDay(hour: 8, minute: 0),
      end: TimeOfDay(hour: 9, minute: 0),
    ),
    Lesson(
      subject: 'Mathematics',
      className: '3 Mesra',
      start: TimeOfDay(hour: 9, minute: 0),
      end: TimeOfDay(hour: 10, minute: 0),
    ),
    Lesson(
      subject: 'Add. Maths',
      className: '4 Bijak',
      start: TimeOfDay(hour: 11, minute: 0),
      end: TimeOfDay(hour: 12, minute: 0),
    ),
  ],
  DateTime.wednesday: [
    Lesson(
      subject: 'Physics',
      className: '5 Bijak',
      start: TimeOfDay(hour: 7, minute: 30),
      end: TimeOfDay(hour: 8, minute: 30),
    ),
    Lesson(
      subject: 'Mathematics',
      className: '4 Cemerlang',
      start: TimeOfDay(hour: 10, minute: 0),
      end: TimeOfDay(hour: 11, minute: 0),
    ),
  ],
  DateTime.thursday: [
    Lesson(
      subject: 'Add. Maths',
      className: '3 Bestari',
      start: TimeOfDay(hour: 8, minute: 0),
      end: TimeOfDay(hour: 9, minute: 30),
    ),
    Lesson(
      subject: 'Physics',
      className: '5 Bijak',
      start: TimeOfDay(hour: 11, minute: 0),
      end: TimeOfDay(hour: 12, minute: 0),
    ),
    Lesson(
      subject: 'Mathematics',
      className: '4 Bijak',
      start: TimeOfDay(hour: 12, minute: 0),
      end: TimeOfDay(hour: 13, minute: 0),
    ),
  ],
  DateTime.friday: [
    Lesson(
      subject: 'Mathematics',
      className: '3 Mesra',
      start: TimeOfDay(hour: 8, minute: 0),
      end: TimeOfDay(hour: 9, minute: 0),
    ),
    Lesson(
      subject: 'Add. Maths',
      className: '4 Bijak',
      start: TimeOfDay(hour: 9, minute: 0),
      end: TimeOfDay(hour: 10, minute: 0),
    ),
  ],
};

const _weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'];
const _weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];

/// The teacher's weekly timetable (the fourth tab of [TeacherShell]): the
/// selected day's date, the lesson happening soon, the day's lessons on an
/// hour timeline, and a Monday to Friday day picker.
class TimetableScreen extends StatefulWidget {
  const TimetableScreen({super.key, this.lessonsByWeekday, this.now});

  /// Lessons for each school day, keyed by [DateTime.weekday]
  /// (1 = Monday ... 5 = Friday). Defaults to sample data.
  final Map<int, List<Lesson>>? lessonsByWeekday;

  /// Clock for today's date and the next lesson; overridable in tests.
  final DateTime Function()? now;

  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen> {
  /// The selected school day, as a [DateTime.weekday] (1 to 5).
  late int _weekday;

  DateTime get _now => (widget.now ?? DateTime.now)();

  Map<int, List<Lesson>> get _week => widget.lessonsByWeekday ?? _sampleWeek;

  @override
  void initState() {
    super.initState();
    final today = _now.weekday;
    // On a weekend, open on Monday.
    _weekday = today <= DateTime.friday ? today : DateTime.monday;
  }

  /// The date of [weekday] in this school week; on a weekend, next week's.
  DateTime _dateOf(int weekday, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final monday = now.weekday <= DateTime.friday
        ? DateTime(today.year, today.month, today.day - (now.weekday - 1))
        : DateTime(today.year, today.month, today.day + (8 - now.weekday));
    return DateTime(monday.year, monday.month, monday.day + weekday - 1);
  }

  List<Lesson> _lessonsOf(int weekday) => [...?_week[weekday]]
    ..sort(
      (a, b) => (a.start.hour * 60 + a.start.minute).compareTo(
        b.start.hour * 60 + b.start.minute,
      ),
    );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = _now;
    final date = _dateOf(_weekday, now);
    final isToday = DateUtils.isSameDay(date, now);
    final lessons = _lessonsOf(_weekday);
    // Today: the lesson in progress or next. Another day: its first lesson.
    final Lesson? upcoming = isToday
        ? nextLesson(lessons, now)
        : (lessons.isEmpty ? null : lessons.first);
    const gap = SizedBox(height: AppSpacing.section);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.section,
                AppSpacing.screen,
                8,
              ),
              child: Text(
                'Timetable',
                style: text.titleLarge,
                textAlign: TextAlign.center,
              ),
            ),
            const Divider(),
            Expanded(
              child: SingleChildScrollView(
                key: const Key('timetable-scroll'),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screen,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    gap,
                    _DateHeader(date: date, isToday: isToday),
                    gap,
                    _HappeningSoonCard(
                      lesson: upcoming,
                      isToday: isToday,
                      date: date,
                      now: now,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isToday
                                ? 'Today’s Schedule'
                                : '${_weekdayNames[_weekday - 1]}’s Schedule',
                            style: text.titleMedium,
                          ),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.tonalIcon(
                          key: const Key('edit-timetable'),
                          onPressed: () => HomeTab.showNotImplemented(
                            context,
                            'Edit timetable',
                          ),
                          icon: const Icon(Icons.edit_rounded, size: 20),
                          label: const Text('Edit'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DashboardCard(
                      color: AppColors.surface,
                      padding: const EdgeInsets.fromLTRB(8, 16, 16, 16),
                      child: lessons.isEmpty
                          ? const _NoLessons()
                          : _HourTimeline(
                              lessons: lessons,
                              highlighted: isToday ? upcoming : null,
                              now: isToday ? now : null,
                            ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Sample timetable',
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(
                        color: AppColors.navyMuted,
                      ),
                    ),
                    gap,
                  ],
                ),
              ),
            ),
            _DaySelector(
              selected: _weekday,
              today: now.weekday,
              onSelected: (day) => setState(() => _weekday = day),
            ),
          ],
        ),
      ),
    );
  }
}

/// e.g. "16 October 2026 | Monday", with a "Today" chip.
class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.date, required this.isToday});

  final DateTime date;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        Text(DateFormats.dayMonthYear(date), style: text.titleMedium),
        // The bar between the date and the weekday, as tall as the text.
        Container(
          width: 1.5,
          height: MediaQuery.textScalerOf(context).scale(22),
          color: AppColors.divider,
        ),
        Text(
          _weekdayNames[date.weekday - 1],
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        if (isToday)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.dateChip,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Today',
              style: text.labelMedium?.copyWith(color: AppColors.navy),
            ),
          ),
      ],
    );
  }
}

/// The lesson happening now or next, with its time and classroom.
class _HappeningSoonCard extends StatelessWidget {
  const _HappeningSoonCard({
    required this.lesson,
    required this.isToday,
    required this.date,
    required this.now,
  });

  final Lesson? lesson;
  final bool isToday;

  /// The selected day, for the lesson's start and end times.
  final DateTime date;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final current = lesson;
    final String label;
    if (current != null && isToday && current.isInProgress(now)) {
      label = 'Happening Now';
    } else if (current != null && !isToday) {
      label = 'First Class';
    } else {
      label = 'Happening Soon';
    }

    Widget detail(IconData icon, String name, String value) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.blue),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$name: ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: value),
                ],
              ),
              style: text.bodyLarge?.copyWith(color: AppColors.navy),
            ),
          ),
        ],
      ),
    );

    return DashboardCard(
      key: const Key('happening-soon'),
      color: AppColors.cardTint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: text.bodySmall?.copyWith(
              color: AppColors.blue,
              fontWeight: FontWeight.w700,
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 4),
          if (current == null)
            Text(
              isToday ? 'No more classes today' : 'No classes this day',
              style: text.titleMedium,
            )
          else ...[
            Text(current.subject, style: text.titleMedium),
            detail(
              Icons.schedule_rounded,
              'Time',
              '${DateFormats.time(current.startOn(date))} – '
                  '${DateFormats.time(current.endOn(date))}',
            ),
            detail(Icons.location_on_outlined, 'Location', current.className),
          ],
        ],
      ),
    );
  }
}

/// Shown in place of the timeline on a day without lessons.
class _NoLessons extends StatelessWidget {
  const _NoLessons();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
      child: Column(
        children: [
          const Icon(
            Icons.event_available_rounded,
            size: 32,
            color: AppColors.blue,
          ),
          const SizedBox(height: 8),
          Text('No classes scheduled', style: text.titleSmall),
        ],
      ),
    );
  }
}

/// Hour labels down the left, a vertical line, and each lesson as a block
/// placed and sized by its start and end time.
class _HourTimeline extends StatelessWidget {
  const _HourTimeline({
    required this.lessons,
    required this.highlighted,
    required this.now,
  });

  /// Sorted by start time; not empty.
  final List<Lesson> lessons;

  /// The lesson happening now or next today, drawn with a blue outline.
  final Lesson? highlighted;

  /// Today's time, for the "now" line; null on other days.
  final DateTime? now;

  static const _labelWidth = 52.0;
  static const _lineGap = 12.0;

  /// Room above the first hour label and below the last, so neither is cut.
  static const _labelPad = 10.0;

  /// Block fills, cycled per subject so the same subject keeps its colour.
  static const _fills = [
    AppColors.blueTint,
    AppColors.cardTint,
    AppColors.scheduleCard,
    AppColors.classChip,
  ];

  static int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Taller hours with larger system text, so blocks keep their lines.
    final hourHeight = MediaQuery.textScalerOf(context).scale(84);
    final firstHour = lessons
        .map((l) => l.start.hour)
        .reduce((a, b) => a < b ? a : b);
    final lastHour = lessons
        .map((l) => l.end.minute > 0 ? l.end.hour + 1 : l.end.hour)
        .reduce((a, b) => a > b ? a : b);
    final startMinute = firstHour * 60;
    double y(int minute) =>
        _labelPad + (minute - startMinute) / 60 * hourHeight;
    final height = y(lastHour * 60) + _labelPad;

    final subjects = <String>[];
    for (final lesson in lessons) {
      if (!subjects.contains(lesson.subject)) subjects.add(lesson.subject);
    }

    final clock = now;
    final nowMinute = clock == null ? null : clock.hour * 60 + clock.minute;
    const blockLeft = _labelWidth + _lineGap + 8;

    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var hour = firstHour; hour <= lastHour; hour++) ...[
            // Hour label, centred on its line.
            Positioned(
              top: y(hour * 60) - 9,
              left: 0,
              width: _labelWidth,
              child: Text(
                '$hour:00',
                textAlign: TextAlign.right,
                maxLines: 1,
                style: text.bodySmall?.copyWith(
                  color: AppColors.navyMuted,
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                ),
              ),
            ),
            // Faint hour line behind the blocks.
            Positioned(
              top: y(hour * 60),
              left: _labelWidth + _lineGap,
              right: 0,
              child: Container(
                height: 1,
                color: AppColors.divider.withValues(alpha: 0.6),
              ),
            ),
          ],
          // The vertical timeline.
          Positioned(
            top: _labelPad,
            bottom: _labelPad,
            left: _labelWidth + _lineGap - 1,
            child: Container(width: 2, color: AppColors.divider),
          ),
          // The current time: a dot on the timeline, its line behind the
          // blocks.
          if (nowMinute != null &&
              nowMinute >= startMinute &&
              nowMinute <= lastHour * 60)
            Positioned(
              key: const Key('timetable-now'),
              top: y(nowMinute) - 5,
              left: _labelWidth + _lineGap - 5,
              right: 0,
              child: IgnorePointer(
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        color: AppColors.blue,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Expanded(
                      child: Container(height: 2, color: AppColors.blue),
                    ),
                  ],
                ),
              ),
            ),
          for (final lesson in lessons)
            Positioned(
              top: y(_minutes(lesson.start)) + 2,
              height: y(_minutes(lesson.end)) - y(_minutes(lesson.start)) - 4,
              left: blockLeft,
              right: 0,
              child: _LessonBlock(
                lesson: lesson,
                fill: _fills[subjects.indexOf(lesson.subject) % _fills.length],
                highlighted: identical(lesson, highlighted),
              ),
            ),
        ],
      ),
    );
  }
}

/// One lesson on the timeline: subject, time and classroom.
class _LessonBlock extends StatelessWidget {
  const _LessonBlock({
    required this.lesson,
    required this.fill,
    required this.highlighted,
  });

  final Lesson lesson;
  final Color fill;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: '${lesson.subject}, ${lesson.timeRange}, ${lesson.className}',
      excludeSemantics: true,
      child: Container(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: highlighted ? AppColors.blue : AppColors.divider,
            width: highlighted ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Accent strip down the left edge.
            Container(
              width: 5,
              color: highlighted ? AppColors.blue : AppColors.yellow,
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final roomy =
                      constraints.maxHeight >=
                      MediaQuery.textScalerOf(context).scale(66);
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: roomy
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                lesson.subject,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleSmall?.copyWith(
                                  color: AppColors.navy,
                                ),
                              ),
                              Text(
                                lesson.timeRange,
                                maxLines: 1,
                                style: text.bodySmall?.copyWith(
                                  color: AppColors.navyMuted,
                                ),
                              ),
                              Text(
                                lesson.className,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.labelMedium?.copyWith(
                                  color: AppColors.navy,
                                ),
                              ),
                            ],
                          )
                        // Short lessons fit on one line.
                        : Center(
                            child: Text(
                              '${lesson.subject} · ${lesson.timeRange} · '
                              '${lesson.className}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.labelMedium?.copyWith(
                                color: AppColors.navy,
                              ),
                            ),
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Monday to Friday, pinned above the navigation bar.
class _DaySelector extends StatelessWidget {
  const _DaySelector({
    required this.selected,
    required this.today,
    required this.onSelected,
  });

  /// The selected [DateTime.weekday].
  final int selected;

  /// Today's [DateTime.weekday], marked with a dot.
  final int today;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            for (var day = DateTime.monday; day <= DateTime.friday; day++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: _DayButton(
                    day: day,
                    selected: day == selected,
                    isToday: day == today,
                    style: text.labelLarge,
                    onTap: () => onSelected(day),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.day,
    required this.selected,
    required this.isToday,
    required this.style,
    required this.onTap,
  });

  final int day;
  final bool selected;
  final bool isToday;
  final TextStyle? style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: _weekdayNames[day - 1],
    excludeSemantics: true,
    child: Material(
      color: selected ? AppColors.blueTint : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? AppColors.blue : Colors.transparent,
          width: 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('timetable-day-$day'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _weekdayShort[day - 1],
                  style: style?.copyWith(
                    color: selected ? AppColors.navy : AppColors.navLabel,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
              if (isToday)
                Container(
                  margin: const EdgeInsets.only(top: 3),
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: AppColors.blue,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
