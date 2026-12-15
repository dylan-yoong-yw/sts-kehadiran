import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/attendance_register.dart';
import 'package:sts_kehadiran/models/monthly_summary.dart';
import 'package:sts_kehadiran/services/ai_client.dart';
import 'package:sts_kehadiran/services/ai_summary_service.dart';
import 'package:sts_kehadiran/services/summary_repository.dart';

import 'helpers/ai_summary_fixtures.dart';

void main() {
  late List<AttendanceRegister> registers;
  late InMemorySummaryRepository repository;

  setUp(() {
    registers = octoberRegisters();
    repository = InMemorySummaryRepository();
  });

  AiSummaryService service(AiClient ai, {Duration? timeout}) =>
      AiSummaryService(
        registerService: StubRegisterService(() => registers),
        studentService: const StubStudentService(students),
        aiClient: ai,
        summaryRepository: repository,
        now: () => DateTime(2026, 10, 25, 9),
        timeout: timeout ?? const Duration(seconds: 10),
      );

  Future<AiSummaryResult> generate(
    AiSummaryService service, {
    SummaryLanguage language = SummaryLanguage.en,
  }) => service.generate(
    schoolClass: bijak,
    month: DateTime(2026, 10),
    language: language,
    uid: 'teacher-1',
  );

  group('AiSummaryService (FR-AI-01)', () {
    test('AC1: an English summary with the same rate as the app', () async {
      final result = await generate(
        service(FakeAiClient(delay: Duration.zero)),
      );

      expect(result, isA<AiSummarySuccess>());
      final success = result as AiSummarySuccess;
      // 7 attended of 12 marks = 58.3%, as counted by the app.
      expect(success.stats.classRate, closeTo(58.33, 0.01));
      expect(success.summary.text, contains('58.3%'));
      expect(success.summary.text, startsWith('In October 2026'));
      expect(success.reused, isFalse);
    });

    test('AC2: a summary in Bahasa Melayu', () async {
      final result = await generate(
        service(FakeAiClient(delay: Duration.zero)),
        language: SummaryLanguage.ms,
      );

      final text = (result as AiSummarySuccess).summary.text;
      expect(text, startsWith('Pada Oktober 2026'));
      expect(text, contains('58.3%'));
    });

    test('sends codes only and shows names on the phone', () async {
      final ai = RecordingAiClient((prompt) {
        return FakeAiClient(delay: Duration.zero)
            .generate(systemInstruction: '', prompt: prompt);
      });

      final result = await generate(service(ai));

      final sent = ai.prompts.single;
      for (final student in students) {
        expect(sent, isNot(contains(student.name)));
        expect(sent, isNot(contains(student.guardianPhone)));
      }
      expect(sent, contains('S02'));
      final text = (result as AiSummarySuccess).summary.text;
      expect(text, contains('Bob Lee'));
      expect(text, isNot(contains('S02')));
    });

    test(
      'saves the summary and reuses it while the data is the same',
      () async {
        final ai = FakeAiClient(delay: Duration.zero);
        final first = await generate(service(ai));
        final second = await generate(service(ai));

        expect(ai.calls, 1);
        expect((second as AiSummarySuccess).reused, isTrue);
        expect(second.summary.text, (first as AiSummarySuccess).summary.text);
        expect(
          await repository.requestsOn('teacher-1', DateTime(2026, 10, 25)),
          1,
        );
      },
    );

    test('asks again once the attendance has changed', () async {
      final ai = FakeAiClient(delay: Duration.zero);
      await generate(service(ai));
      registers = [
        ...registers,
        register(DateTime(2026, 10, 7), 'P', 'P', 'P'),
      ];

      final result = await generate(service(ai));

      expect(ai.calls, 2);
      expect((result as AiSummarySuccess).reused, isFalse);
    });

    test('saves a rating', () async {
      final s = service(FakeAiClient(delay: Duration.zero));
      final result = await generate(s) as AiSummarySuccess;

      await s.rate(result.summary, 'teacher-1', SummaryRating.up);

      expect(repository.ratings.values, [SummaryRating.up]);
    });
  });

  group('AiSummaryService fallback (FR-AI-03)', () {
    test('no records: a message, no AI call and no quota used', () async {
      registers = [];
      final ai = FakeAiClient(delay: Duration.zero);

      final result = await generate(service(ai));

      expect((result as AiSummaryFallback).failure, AiFailure.noRecords);
      expect(result.failure.canRetry, isFalse);
      expect(ai.calls, 0);
      expect(
        await repository.requestsOn('teacher-1', DateTime(2026, 10, 25)),
        0,
      );
    });

    test('AC1: offline gives the message and statistics', () async {
      final result = await generate(
        service(
          RecordingAiClient(
            (_) => throw const AiUnavailableException(AiProblem.offline),
          ),
        ),
      );

      final fallback = result as AiSummaryFallback;
      expect(fallback.failure, AiFailure.offline);
      expect(fallback.failure.canRetry, isTrue);
      expect(fallback.stats.classRate, closeTo(58.33, 0.01));
      expect(fallback.names['s2'], 'Bob Lee');
    });

    test('a busy AI says to try again later, with Retry', () async {
      final result = await generate(
        service(
          RecordingAiClient(
            (_) => throw const AiUnavailableException(AiProblem.busy),
          ),
        ),
      );

      final fallback = result as AiSummaryFallback;
      expect(fallback.failure, AiFailure.busy);
      expect(fallback.failure.canRetry, isTrue);
    });

    test('AC2: no reply within the time limit gives the timeout', () async {
      final never = Completer<String>();
      final result = await generate(
        service(
          RecordingAiClient((_) => never.future),
          timeout: const Duration(milliseconds: 50),
        ),
      );

      expect((result as AiSummaryFallback).failure, AiFailure.timeout);
    });

    test('a reply with a wrong number is not shown or saved', () async {
      final result = await generate(
        service(
          RecordingAiClient(
            (_) async =>
                'In October 2026 attendance was 58.3%, and 99.9% '
                'of students were present on Monday.',
          ),
        ),
      );

      expect((result as AiSummaryFallback).failure, AiFailure.unverified);
      expect(
        await repository.find(bijak.id, DateTime(2026, 10), SummaryLanguage.en),
        isNull,
      );
    });

    test('the daily limit stops the request and disables Retry', () async {
      for (var i = 0; i < AiSummaryService.dailyLimit; i++) {
        await repository.addRequest('teacher-1', DateTime(2026, 10, 25));
      }
      final ai = FakeAiClient(delay: Duration.zero);

      final result = await generate(service(ai));

      expect((result as AiSummaryFallback).failure, AiFailure.quotaReached);
      expect(result.failure.canRetry, isFalse);
      expect(ai.calls, 0);
    });

    test('an error shows the last saved summary', () async {
      await generate(service(FakeAiClient(delay: Duration.zero)));
      registers = [
        ...registers,
        register(DateTime(2026, 10, 7), 'A', 'A', 'A'),
      ];

      final result = await generate(
        service(
          RecordingAiClient(
            (_) => throw const AiUnavailableException(AiProblem.error),
          ),
        ),
      );

      final fallback = result as AiSummaryFallback;
      expect(fallback.failure, AiFailure.unavailable);
      expect(fallback.lastSummary?.text, startsWith('In October 2026'));
    });
  });

  test('statsKey is the same for the same data, whatever the language', () {
    final payload = <String, Object?>{'classRate': 58.3, 'language': 'en'};
    expect(
      AiSummaryService.statsKey(payload),
      AiSummaryService.statsKey({...payload, 'language': 'ms'}),
    );
    expect(
      AiSummaryService.statsKey(payload),
      isNot(AiSummaryService.statsKey({...payload, 'classRate': 58.4})),
    );
  });
}
