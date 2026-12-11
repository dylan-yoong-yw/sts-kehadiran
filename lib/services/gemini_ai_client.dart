import 'package:firebase_ai/firebase_ai.dart';

import 'ai_client.dart';

/// [AiClient] over Google Gemini through Firebase AI Logic, with the free
/// Gemini Developer API (FR-AI-01, C-03, C-04).
///
/// The Gemini API key stays in the Firebase project; the app never holds it
/// (NFR-AI-01, C-06). Firebase App Check, started in `main`, is attached to
/// every request automatically, so only the genuine app can use the quota.
///
/// Asks [model] first; if it is overloaded or rate-limited, asks
/// [fallbackModel] once. The summary service's 10 s limit (NFR-AI-02)
/// covers both tries.
class GeminiAiClient implements AiClient {
  GeminiAiClient({
    this.model = defaultModel,
    this.fallbackModel = defaultFallbackModel,
  });

  /// A stable, high-volume Flash-Lite model that needs no billing (Firebase
  /// AI Logic model list, December 2026): quick for a one-paragraph
  /// summary, and less often overloaded on the free tier. Override with
  /// `--dart-define=GEMINI_MODEL=...` when Google retires it.
  static const defaultModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );

  /// Tried once when [model] is busy; also needs no billing. Override with
  /// `--dart-define=GEMINI_FALLBACK_MODEL=...`.
  static const defaultFallbackModel = String.fromEnvironment(
    'GEMINI_FALLBACK_MODEL',
    defaultValue: 'gemini-3.8-flash',
  );

  /// The Gemini model asked first.
  final String model;

  /// The Gemini model asked when [model] is busy.
  final String fallbackModel;

  @override
  Future<String> generate({
    required String systemInstruction,
    required String prompt,
  }) async {
    try {
      return await _ask(model, systemInstruction, prompt);
    } on AiUnavailableException catch (error) {
      if (error.problem != AiProblem.busy || fallbackModel == model) rethrow;
      return _ask(fallbackModel, systemInstruction, prompt);
    }
  }

  Future<String> _ask(
    String modelName,
    String systemInstruction,
    String prompt,
  ) async {
    final gemini = FirebaseAI.googleAI().generativeModel(
      model: modelName,
      systemInstruction: Content.system(systemInstruction),
      // Low temperature keeps the wording close to the data. Gemini 3.x
      // models always think before answering, MEDIUM by default, which
      // can take longer than the 10 s limit (NFR-AI-02); a short summary
      // of given numbers needs little, so think LOW. The token limit
      // leaves room for that thinking plus a reply of at most 150 words.
      generationConfig: GenerationConfig(
        temperature: 0.2,
        maxOutputTokens: 1024,
        thinkingConfig: ThinkingConfig.withThinkingLevel(ThinkingLevel.low),
      ),
    );
    final GenerateContentResponse response;
    try {
      response = await gemini.generateContent([Content.text(prompt)]);
    } catch (error) {
      throw AiUnavailableException(problemOf(error), '$modelName: $error');
    }
    final text = response.text;
    if (text == null || text.trim().isEmpty) {
      // Blocked by a safety filter, or nothing written.
      throw AiUnavailableException(AiProblem.blocked, modelName);
    }
    return text;
  }

  /// What went wrong, from an error thrown while asking Gemini: overload
  /// and rate limits read as busy, so the user is told to try again later;
  /// network failures as offline; everything else as an AI error.
  static AiProblem problemOf(Object error) {
    final text = error.toString().toLowerCase();
    const busySigns = [
      'overloaded',
      '503',
      '429',
      'resource_exhausted',
      'resource exhausted',
      'rate limit',
      'quota',
    ];
    const offlineSigns = [
      'socketexception',
      'clientexception',
      'failed host lookup',
      'network',
      'connection',
      'xmlhttprequest error',
    ];
    if (busySigns.any(text.contains)) return AiProblem.busy;
    if (offlineSigns.any(text.contains)) return AiProblem.offline;
    return AiProblem.error;
  }
}
