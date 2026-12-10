import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/lesson.dart';
import '../../services/timetable_service.dart';
import '../../widgets/form_error_banner.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/section_app_bar.dart';
import '../../widgets/timetable_widgets.dart';

/// Shows a snackbar after a save, or why it failed.
void _showMessage(ScaffoldMessengerState messenger, String message) => messenger
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(message)));

const _saveFailed = 'Couldn’t save. Check your connection and try again.';

/// Lists one day's lessons with Edit and Delete, and adds lessons, saving
/// each change through the [TimetableService] (Firestore, or sample data).
class EditTimetableScreen extends StatefulWidget {
  const EditTimetableScreen({
    super.key,
    required this.service,
    required this.teacherId,
    this.initialWeekday = DateTime.monday,
  });

  final TimetableService service;
  final String teacherId;

  /// The day shown first, as a [DateTime.weekday] (1 to 5).
  final int initialWeekday;

  @override
  State<EditTimetableScreen> createState() => _EditTimetableScreenState();
}

class _EditTimetableScreenState extends State<EditTimetableScreen> {
  late int _weekday = widget.initialWeekday;
  late final Stream<List<Lesson>> _lessons = widget.service.watchLessons(
    widget.teacherId,
  );

  /// The whole week, for the form's overlap check.
  List<Lesson> _week = const [];

  Future<void> _openForm([Lesson? lesson]) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => LessonFormScreen(
          service: widget.service,
          teacherId: widget.teacherId,
          week: _week,
          lesson: lesson,
          weekday: _weekday,
        ),
      ),
    );
    if (saved != null) _showMessage(messenger, saved);
  }

  Future<void> _delete(Lesson lesson) async {
    final messenger = ScaffoldMessenger.of(context);
    final scheme = Theme.of(context).colorScheme;
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete lesson?'),
            content: Text(
              '${lesson.subject} with ${lesson.className}, '
              '${weekdayNames[lesson.weekday - 1]} ${lesson.timeRange}, '
              'will be removed from your timetable.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    try {
      await widget.service.deleteLesson(widget.teacherId, lesson.id);
      _showMessage(messenger, 'Lesson deleted');
    } catch (error) {
      debugPrint('Could not delete lesson ${lesson.id}: $error');
      _showMessage(messenger, _saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: const SectionAppBar(title: 'Edit Timetable'),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WeekdaySelector(
                  selected: _weekday,
                  onSelected: (day) => setState(() => _weekday = day),
                ),
                Expanded(
                  child: StreamBuilder<List<Lesson>>(
                    stream: _lessons,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const _CenteredText(
                          'Could not load your timetable. Check your '
                          'connection.',
                        );
                      }
                      final week = snapshot.data;
                      if (week == null) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      _week = week;
                      final lessons = week
                          .where((l) => l.weekday == _weekday)
                          .toList();
                      if (lessons.isEmpty) {
                        return _CenteredText(
                          'No lessons on ${weekdayNames[_weekday - 1]} yet.',
                        );
                      }
                      return ListView.separated(
                        key: const Key('edit-timetable-list'),
                        padding: const EdgeInsets.all(AppSpacing.screen),
                        itemCount: lessons.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, i) => _LessonTile(
                          lesson: lessons[i],
                          onEdit: () => _openForm(lessons[i]),
                          onDelete: () => _delete(lessons[i]),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    8,
                    AppSpacing.screen,
                    AppSpacing.section,
                  ),
                  child: GradientButton(
                    buttonKey: const Key('add-lesson'),
                    icon: Icons.add_rounded,
                    label: 'Add Lesson',
                    onPressed: () => _openForm(),
                  ),
                ),
                Text(
                  'Changes are saved straight away.',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(color: AppColors.navyMuted),
                ),
                const SizedBox(height: AppSpacing.section),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CenteredText extends StatelessWidget {
  const _CenteredText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.screen),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    ),
  );
}

/// A lesson with its time and class, and Edit and Delete buttons.
class _LessonTile extends StatelessWidget {
  const _LessonTile({
    required this.lesson,
    required this.onEdit,
    required this.onDelete,
  });

  final Lesson lesson;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            children: [
              Container(
                width: 5,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(lesson.subject, style: text.titleSmall),
                    Text(
                      '${lesson.timeRange} · ${lesson.className}',
                      style: text.bodySmall?.copyWith(
                        color: AppColors.navyMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit ${lesson.subject}',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_rounded, color: AppColors.blue),
              ),
              IconButton(
                tooltip: 'Delete ${lesson.subject}',
                onPressed: onDelete,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Adds a lesson, or edits [lesson]: subject, class, day, start and end.
/// Pops with a message for a snackbar once saved.
class LessonFormScreen extends StatefulWidget {
  const LessonFormScreen({
    super.key,
    required this.service,
    required this.teacherId,
    required this.week,
    this.lesson,
    this.weekday = DateTime.monday,
  });

  final TimetableService service;
  final String teacherId;

  /// The teacher's other lessons, so a new time cannot overlap one.
  final List<Lesson> week;

  /// The lesson to edit; null to add one.
  final Lesson? lesson;

  /// The day a new lesson starts on.
  final int weekday;

  @override
  State<LessonFormScreen> createState() => _LessonFormScreenState();
}

class _LessonFormScreenState extends State<LessonFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _subject = TextEditingController(text: widget.lesson?.subject);
  late final _className = TextEditingController(text: widget.lesson?.className);
  late int _weekday = widget.lesson?.weekday ?? widget.weekday;
  late TimeOfDay _start =
      widget.lesson?.start ?? const TimeOfDay(hour: 8, minute: 0);
  late TimeOfDay _end =
      widget.lesson?.end ?? const TimeOfDay(hour: 9, minute: 0);
  bool _saving = false;
  String? _error;

  bool get _isNew => widget.lesson == null;

  @override
  void dispose() {
    _subject.dispose();
    _className.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool start}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
      helpText: start ? 'Start time' : 'End time',
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        // Keep the lesson's length when moving its start.
        final length =
            (_end.hour * 60 + _end.minute) - (_start.hour * 60 + _start.minute);
        _start = picked;
        final end =
            picked.hour * 60 + picked.minute + (length > 0 ? length : 60);
        if (end < 24 * 60) _end = TimeOfDay(hour: end ~/ 60, minute: end % 60);
      } else {
        _end = picked;
      }
      _error = null;
    });
  }

  /// Why the times cannot be saved; null when they can.
  String? _timeProblem(Lesson lesson) {
    if (lesson.endMinutes <= lesson.startMinutes) {
      return 'The end time must be after the start time.';
    }
    for (final other in widget.week) {
      if (other.id != lesson.id && other.overlaps(lesson)) {
        return 'This overlaps ${other.subject} with ${other.className} '
            '(${other.timeRange}).';
      }
    }
    return null;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final lesson = Lesson(
      id: widget.lesson?.id ?? '',
      weekday: _weekday,
      subject: _subject.text.trim(),
      className: _className.text.trim(),
      start: _start,
      end: _end,
    );
    final problem = _timeProblem(lesson);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_isNew) {
        await widget.service.addLesson(widget.teacherId, lesson);
      } else {
        await widget.service.updateLesson(widget.teacherId, lesson);
      }
      if (!mounted) return;
      Navigator.pop(context, _isNew ? 'Lesson added' : 'Lesson updated');
    } catch (error) {
      debugPrint('Could not save lesson: $error');
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _saveFailed;
        });
      }
    }
  }

  String? _required(String? value, String field) =>
      (value == null || value.trim().isEmpty) ? 'Enter the $field.' : null;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppSpacing.section);
    return Scaffold(
      appBar: SectionAppBar(title: _isNew ? 'Add Lesson' : 'Edit Lesson'),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.screen),
                children: [
                  TextFormField(
                    key: const Key('lesson-subject'),
                    controller: _subject,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Subject',
                      prefixIcon: Icon(Icons.menu_book_rounded),
                      counterText: '',
                    ),
                    validator: (v) => _required(v, 'subject'),
                  ),
                  gap,
                  TextFormField(
                    key: const Key('lesson-class'),
                    controller: _className,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Class',
                      hintText: 'e.g. 4 Bijak',
                      prefixIcon: Icon(Icons.groups_outlined),
                      counterText: '',
                    ),
                    validator: (v) => _required(v, 'class'),
                  ),
                  gap,
                  DropdownButtonFormField<int>(
                    key: const Key('lesson-day'),
                    initialValue: _weekday,
                    style: Theme.of(context).textTheme.bodyLarge,
                    decoration: const InputDecoration(
                      labelText: 'Day',
                      prefixIcon: Icon(Icons.calendar_today_rounded),
                    ),
                    items: [
                      for (
                        var day = DateTime.monday;
                        day <= DateTime.friday;
                        day++
                      )
                        DropdownMenuItem(
                          value: day,
                          child: Text(weekdayNames[day - 1]),
                        ),
                    ],
                    onChanged: (day) => setState(() {
                      _weekday = day ?? _weekday;
                      _error = null;
                    }),
                  ),
                  gap,
                  Row(
                    children: [
                      Expanded(
                        child: _TimeField(
                          key: const Key('lesson-start'),
                          label: 'Start',
                          time: _start,
                          onTap: () => _pickTime(start: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _TimeField(
                          key: const Key('lesson-end'),
                          label: 'End',
                          time: _end,
                          onTap: () => _pickTime(start: false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (_error case final error?) ...[
                    FormErrorBanner(message: error),
                    gap,
                  ],
                  GradientButton(
                    buttonKey: const Key('save-lesson'),
                    label: _isNew ? 'Add Lesson' : 'Save Changes',
                    busy: _saving,
                    busyLabel: 'Saving',
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A time, e.g. "8:00 AM", that opens a time picker when tapped.
class _TimeField extends StatelessWidget {
  const _TimeField({
    super.key,
    required this.label,
    required this.time,
    required this.onTap,
  });

  final String label;
  final TimeOfDay time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.schedule_rounded),
      ),
      child: Text(time.format(context)),
    ),
  );
}
