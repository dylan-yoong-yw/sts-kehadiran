import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/screens/teacher/monthly_summary_screen.dart';
import 'package:sts_kehadiran/services/ai_client.dart';
import 'package:sts_kehadiran/services/my_classes_service.dart';
import 'package:sts_kehadiran/services/register_service.dart';
import 'package:sts_kehadiran/services/student_service.dart';
import 'package:sts_kehadiran/services/summary_repository.dart';

import 'helpers/ai_summary_fixtures.dart';

Future<void> _pumpScreen(
  WidgetTester tester, {
  required AiClient ai,
  List<AttendanceRegister> Function()? registers,
}) async {
  // Tall enough that the whole result is built.
  tester.view.physicalSize = const Size(1080, 3200);
  tester.view.devicePixelRatio = 1.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<MyClassesService>.value(
          value: const StubMyClassesService([bijak]),
        ),
        Provider<RegisterService>.value(
          value: StubRegisterService(registers ?? octoberRegisters),
        ),
        Provider<StudentService>.value(
          value: const StubStudentService(students),
        ),
        Provider<AiClient>.value(value: ai),
        Provider<SummaryRepository>.value(value: InMemorySummaryRepository()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: MonthlySummaryScreen(
          uid: 'teacher-1',
          now: () => DateTime(2026, 10, 25, 9),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('MonthlySummaryScreen (FR-AI-01, FR-AI-03)', () {
    testWidgets('shows the checked summary with its label and names', (
      tester,
    ) async {
      await _pumpScreen(tester, ai: FakeAiClient(delay: Duration.zero));

      expect(find.byKey(const Key('summary-month')), findsOneWidget);
      expect(find.text('October 2026'), findsOneWidget);

      await tester.tap(find.text('Generate AI Summary'));
      await tester.pumpAndSettle();

      expect(find.text('AI-generated – please check'), findsOneWidget);
      expect(find.textContaining('58.3%'), findsOneWidget);
      expect(find.textContaining('Bob Lee'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.byTooltip('Helpful'), findsOneWidget);
    });

    testWidgets('offline: a message, the statistics and Retry', (tester) async {
      await _pumpScreen(
        tester,
        ai: RecordingAiClient(
          (_) => throw const AiUnavailableException(AiProblem.offline),
        ),
      );

      await tester.tap(find.text('Generate AI Summary'));
      await tester.pumpAndSettle();

      expect(
        find.text('You are offline. Showing attendance statistics instead.'),
        findsOneWidget,
      );
      expect(find.text('Class attendance: 58.3%'), findsOneWidget);
      expect(find.text('Bob Lee: 25.0%'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('AI-generated – please check'), findsNothing);
    });

    testWidgets('a month with no records says so', (tester) async {
      await _pumpScreen(
        tester,
        ai: FakeAiClient(delay: Duration.zero),
        registers: () => const [],
      );

      await tester.tap(find.text('Generate AI Summary'));
      await tester.pumpAndSettle();

      expect(
        find.text('No attendance recorded for this month.'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsNothing);
    });
  });
}
