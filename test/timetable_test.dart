import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/data/mock_schedule.dart';
import 'package:sts_kehadiran/models/lesson.dart';
import 'package:sts_kehadiran/screens/teacher/timetable_screen.dart';
import 'package:sts_kehadiran/services/timetable_service.dart';

const _teacher = 'teacher-1';

/// Tuesday 8 December 2026, 9:20 AM.
final _now = DateTime(2026, 12, 8, 9, 20);

const _maths = Lesson(
  id: 'm1',
  weekday: DateTime.tuesday,
  subject: 'Mathematics',
  className: '4 Bijak',
  start: TimeOfDay(hour: 8, minute: 0),
  end: TimeOfDay(hour: 9, minute: 0),
);

/// An in-memory timetable that can be made to fail.
class _FailingTimetable extends InMemoryTimetableService {
  _FailingTimetable();

  bool fail = false;

  @override
  Future<void> addLesson(String teacherId, Lesson lesson) => fail
      ? Future.error(Exception('offline'))
      : super.addLesson(teacherId, lesson);
}

Future<void> _pumpScreen(WidgetTester tester, TimetableService service) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: TimetableScreen(
          service: service,
          teacherId: _teacher,
          now: () => _now,
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _openEditor(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('edit-timetable')));
  await tester.pumpAndSettle();
}

Future<void> _fillForm(
  WidgetTester tester, {
  String? subject,
  String? className,
}) async {
  if (subject != null) {
    await tester.enterText(find.byKey(const Key('lesson-subject')), subject);
  }
  if (className != null) {
    await tester.enterText(find.byKey(const Key('lesson-class')), className);
  }
}

Future<void> _save(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('save-lesson')));
  await tester.tap(find.byKey(const Key('save-lesson')));
  await tester.pumpAndSettle();
}

void main() {
  group('Lesson', () {
    test('round-trips through its Firestore fields', () {
      final map = _maths.toMap();
      expect(map, {
        'subject': 'Mathematics',
        'className': '4 Bijak',
        'weekday': 2,
        'start': '08:00',
        'end': '09:00',
      });
      expect(Lesson.fromMap('m1', map), _maths);
    });

    test('rejects missing or invalid fields', () {
      for (final bad in [
        <String, dynamic>{},
        {..._maths.toMap(), 'subject': '  '},
        {..._maths.toMap(), 'weekday': 6},
        {..._maths.toMap(), 'weekday': '2'},
        {..._maths.toMap(), 'start': '8am'},
        {..._maths.toMap(), 'end': '25:00'},
      ]) {
        expect(() => Lesson.fromMap('x', bad), throwsFormatException);
      }
    });

    test('overlaps only lessons on the same day at the same time', () {
      final next = _maths.copyWith(
        id: 'm2',
        start: const TimeOfDay(hour: 9, minute: 0),
        end: const TimeOfDay(hour: 10, minute: 0),
      );
      expect(_maths.overlaps(next), isFalse);
      expect(
        _maths.overlaps(
          next.copyWith(start: const TimeOfDay(hour: 8, minute: 30)),
        ),
        isTrue,
      );
      expect(
        _maths.overlaps(_maths.copyWith(weekday: DateTime.monday)),
        isFalse,
      );
    });
  });

  group('InMemoryTimetableService', () {
    test('adds, edits and deletes a teacher\'s lessons', () async {
      final service = InMemoryTimetableService();
      final updates = <List<Lesson>>[];
      final sub = service.watchLessons(_teacher).listen(updates.add);

      await service.addLesson(_teacher, _maths.copyWith(id: ''));
      await pumpEventQueue();
      final added = updates.last.single;
      expect(added.id, isNotEmpty);
      expect(added.subject, 'Mathematics');

      await service.updateLesson(
        _teacher,
        added.copyWith(className: '3 Mesra'),
      );
      await pumpEventQueue();
      expect(updates.last.single.className, '3 Mesra');

      await service.deleteLesson(_teacher, added.id);
      await pumpEventQueue();
      expect(updates.last, isEmpty);
      // Other teachers are untouched.
      expect(service.lessonsOf('someone-else'), isEmpty);
      await sub.cancel();
    });

    test('the sample gives each teacher the sample week', () {
      final service = MockTimetableService();
      expect(service.lessonsOf(_teacher), hasLength(MockSchedule.week.length));
      expect(service.lessonsOf(_teacher).map((l) => l.weekday).toSet(), {
        1,
        2,
        3,
        4,
        5,
      });
    });
  });

  group('TimetableScreen', () {
    testWidgets('shows the selected day\'s lessons from the service', (
      tester,
    ) async {
      await _pumpScreen(tester, InMemoryTimetableService(sampleWeek: [_maths]));
      // 9:20 is after the only lesson, so nothing is coming up.
      expect(find.text('No more classes today'), findsOneWidget);
      expect(find.text('Mathematics'), findsOneWidget);

      await tester.tap(find.byKey(const Key('timetable-day-3')));
      await tester.pump();
      expect(find.text('No classes scheduled'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('labels the class as "Class"', (tester) async {
      await _pumpScreen(
        tester,
        InMemoryTimetableService(
          sampleWeek: [
            _maths.copyWith(
              start: const TimeOfDay(hour: 10, minute: 0),
              end: const TimeOfDay(hour: 11, minute: 0),
            ),
          ],
        ),
      );
      expect(find.text('Happening Soon'), findsOneWidget);
      expect(find.textContaining('Class: '), findsOneWidget);
      expect(find.textContaining('Location'), findsNothing);
    });
  });

  group('EditTimetableScreen', () {
    testWidgets('adds a lesson, which shows on the timetable', (tester) async {
      final service = InMemoryTimetableService(sampleWeek: [_maths]);
      await _pumpScreen(tester, service);
      await _openEditor(tester);
      expect(find.text('Edit Timetable'), findsOneWidget);

      await tester.tap(find.byKey(const Key('add-lesson')));
      await tester.pumpAndSettle();
      await _fillForm(tester, subject: 'Physics', className: '5 Bijak');
      // Starts at 8:00 by default, which overlaps Mathematics.
      await _save(tester);
      expect(find.textContaining('This overlaps Mathematics'), findsOneWidget);

      await tester.tap(find.byKey(const Key('lesson-day')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wednesday').last);
      await tester.pumpAndSettle();
      await _save(tester);
      expect(find.text('Lesson added'), findsOneWidget);

      final physics = service
          .lessonsOf(_teacher)
          .singleWhere((l) => l.subject == 'Physics');
      expect(physics.weekday, DateTime.wednesday);
      expect(physics.className, '5 Bijak');
      expect(physics.start, const TimeOfDay(hour: 8, minute: 0));
    });

    testWidgets('requires a subject and class', (tester) async {
      final service = InMemoryTimetableService();
      await _pumpScreen(tester, service);
      await _openEditor(tester);
      await tester.tap(find.byKey(const Key('add-lesson')));
      await tester.pumpAndSettle();
      await _save(tester);
      expect(find.text('Enter the subject.'), findsOneWidget);
      expect(find.text('Enter the class.'), findsOneWidget);
      expect(service.lessonsOf(_teacher), isEmpty);
    });

    testWidgets('edits a lesson', (tester) async {
      final service = InMemoryTimetableService(sampleWeek: [_maths]);
      await _pumpScreen(tester, service);
      await _openEditor(tester);
      await tester.tap(find.byTooltip('Edit Mathematics'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Lesson'), findsOneWidget);
      await _fillForm(tester, className: '3 Mesra');
      await _save(tester);
      expect(find.text('Lesson updated'), findsOneWidget);
      expect(service.lessonsOf(_teacher).single.className, '3 Mesra');
      expect(service.lessonsOf(_teacher).single.id, 'm1');
    });

    testWidgets('deletes a lesson after confirming', (tester) async {
      final service = InMemoryTimetableService(sampleWeek: [_maths]);
      await _pumpScreen(tester, service);
      await _openEditor(tester);

      await tester.tap(find.byTooltip('Delete Mathematics'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(service.lessonsOf(_teacher), hasLength(1));

      await tester.tap(find.byTooltip('Delete Mathematics'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Lesson deleted'), findsOneWidget);
      expect(service.lessonsOf(_teacher), isEmpty);
      expect(find.text('No lessons on Tuesday yet.'), findsOneWidget);
    });

    testWidgets('keeps the form open when saving fails', (tester) async {
      final service = _FailingTimetable()..fail = true;
      await _pumpScreen(tester, service);
      await _openEditor(tester);
      await tester.tap(find.byKey(const Key('add-lesson')));
      await tester.pumpAndSettle();
      await _fillForm(tester, subject: 'Physics', className: '5 Bijak');
      await _save(tester);
      expect(
        find.text('Couldn’t save. Check your connection and try again.'),
        findsOneWidget,
      );
      expect(find.text('Add Lesson'), findsWidgets);
      expect(service.lessonsOf(_teacher), isEmpty);
    });
  });
  testWidgets('rejects an end time before or equal to the start time', (
    tester,
  ) async {
    final service = InMemoryTimetableService();
    await _pumpScreen(tester, service);
    await _openEditor(tester);
    await tester.tap(find.byKey(const Key('add-lesson')));
    await tester.pumpAndSettle();
    await _fillForm(tester, subject: 'Physics', className: '5 Bijak');

    Future<void> setEndTime(String hour, String minute) async {
      await tester.ensureVisible(find.byKey(const Key('lesson-end')));
      await tester.tap(find.byKey(const Key('lesson-end')));
      await tester.pumpAndSettle();
      final dialog = find.byType(TimePickerDialog);
      final l10n = MaterialLocalizations.of(tester.element(dialog));
      await tester.tap(find.byTooltip(l10n.inputTimeModeButtonLabel));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: dialog,
        matching: find.byType(TextFormField),
      );
      await tester.enterText(fields.at(0), hour);
      await tester.enterText(fields.at(1), minute);
      await tester.tap(
        find.descendant(of: dialog, matching: find.text(l10n.okButtonLabel)),
      );
      await tester.pumpAndSettle();
    }

    // Default start is 8:00 AM, default end is 9:00 AM (stays AM).
    await setEndTime('7', '30');
    await _save(tester);
    expect(
      find.text('The end time must be after the start time.'),
      findsOneWidget,
    );
    expect(service.lessonsOf(_teacher), isEmpty);

    // Boundary: end time equal to start time (8:00 AM).
    await setEndTime('8', '00');
    await _save(tester);
    expect(
      find.text('The end time must be after the start time.'),
      findsOneWidget,
    );
    expect(service.lessonsOf(_teacher), isEmpty);
  });
}
