import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/monthly_summary.dart';
import 'package:sts_kehadiran/services/ai_client.dart';
import 'package:sts_kehadiran/services/gemini_ai_client.dart';
import 'package:sts_kehadiran/services/summary_repository.dart';

final _summary = MonthlySummary(
  classId: '5-bijak',
  className: '5 Bijak',
  month: DateTime(2026, 10),
  language: SummaryLanguage.ms,
  text: 'Pada Oktober 2026, kadar kehadiran 5 Bijak ialah 58.3%.',
  statsKey: '1a2b3c4d',
  generatedBy: 'teacher-1',
  generatedAt: DateTime(2026, 10, 25, 9),
);

/// Lets writes that are not awaited reach the fake database.
Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreSummaryRepository repository;

  setUp(() {
    db = FakeFirebaseFirestore();
    repository = FirestoreSummaryRepository(firestore: db);
  });

  group('FirestoreSummaryRepository (FR-AI-01, NFR-AI-03)', () {
    test('saves a summary at its fixed ID and finds it again', () async {
      await repository.save(_summary);
      await _flush();

      final doc = await db.doc('aiSummaries/5-bijak_2026-10_ms').get();
      expect(doc.data(), containsPair('month', '2026-10'));
      expect(doc.data(), containsPair('language', 'ms'));
      expect(doc.data(), contains('generatedAt'));

      final found = await repository.find(
        '5-bijak',
        DateTime(2026, 10),
        SummaryLanguage.ms,
      );
      expect(found?.text, _summary.text);
      expect(found?.statsKey, '1a2b3c4d');
      expect(found?.month, DateTime(2026, 10));
    });

    test('finds nothing for another month or language', () async {
      await repository.save(_summary);
      await _flush();

      expect(
        await repository.find(
          '5-bijak',
          DateTime(2026, 10),
          SummaryLanguage.en,
        ),
        isNull,
      );
      expect(
        await repository.find('5-bijak', DateTime(2026, 9), SummaryLanguage.ms),
        isNull,
      );
    });

    test('ignores a broken saved summary', () async {
      await db.doc('aiSummaries/5-bijak_2026-10_ms').set({
        'classId': '5-bijak',
      });

      expect(
        await repository.find(
          '5-bijak',
          DateTime(2026, 10),
          SummaryLanguage.ms,
        ),
        isNull,
      );
    });

    test('counts requests per user per day', () async {
      final day = DateTime(2026, 10, 25, 9);
      expect(await repository.requestsOn('teacher-1', day), 0);

      await repository.addRequest('teacher-1', day);
      await _flush();
      await repository.addRequest('teacher-1', day);
      await _flush();

      expect(await repository.requestsOn('teacher-1', day), 2);
      expect(await repository.requestsOn('teacher-2', day), 0);
      expect(
        await repository.requestsOn('teacher-1', DateTime(2026, 10, 26)),
        0,
      );
      final doc = await db.doc('aiUsage/teacher-1_2026-10-25').get();
      expect(doc.data(), {
        'uid': 'teacher-1',
        'date': '2026-10-25',
        'requestCount': 2,
      });
    });

    test('saves one rating per user per summary', () async {
      await repository.rate(_summary.id, 'teacher-1', SummaryRating.up);
      await _flush();
      await repository.rate(_summary.id, 'teacher-1', SummaryRating.down);
      await _flush();

      final docs = await db.collection('aiFeedback').get();
      expect(docs.docs.single.id, '5-bijak_2026-10_ms_teacher-1');
      expect(docs.docs.single.data(), containsPair('rating', 'down'));
    });
  });

  group('MonthlySummary fields', () {
    test('toMap and fromMap round-trip', () {
      final copy = MonthlySummary.fromMap({
        ..._summary.toMap(),
        'generatedAt': DateTime(2026, 10, 25, 9),
      });

      expect(copy.id, _summary.id);
      expect(copy.text, _summary.text);
      expect(copy.language, SummaryLanguage.ms);
      expect(copy.generatedAt, DateTime(2026, 10, 25, 9));
    });

    test('fromMap rejects a summary without text or a bad month', () {
      final map = _summary.toMap();
      expect(
        () => MonthlySummary.fromMap({...map, 'summaryText': ' '}),
        throwsFormatException,
      );
      expect(
        () => MonthlySummary.fromMap({...map, 'month': 'October'}),
        throwsFormatException,
      );
    });
  });

  group('GeminiAiClient.problemOf', () {
    test('network failures read as offline', () {
      expect(
        GeminiAiClient.problemOf(
          Exception('SocketException: Failed host lookup'),
        ),
        AiProblem.offline,
      );
      expect(
        GeminiAiClient.problemOf(
          Exception('ClientException: XMLHttpRequest error'),
        ),
        AiProblem.offline,
      );
    });

    test('overload and rate limits read as busy', () {
      expect(
        GeminiAiClient.problemOf(
          Exception(
            'Gemini Developer API is overloaded. Please try again later.',
          ),
        ),
        AiProblem.busy,
      );
      expect(
        GeminiAiClient.problemOf(Exception('Quota exceeded for model')),
        AiProblem.busy,
      );
    });

    test('other failures read as AI errors', () {
      expect(
        GeminiAiClient.problemOf(
          Exception('[app-check/fetch-status-error] HTTP status: 403'),
        ),
        AiProblem.error,
      );
    });
  });
}
