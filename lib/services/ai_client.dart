import 'dart:convert';

/// Sends a prompt to a text-generation AI and returns its reply
/// (FR-AI-01). The app uses Gemini through Firebase AI Logic; tests and the
/// in-app sample use [FakeAiClient], so the whole summary flow can run
/// without the network or the free-tier quota.
abstract class AiClient {
  /// The AI's reply to [prompt], following [systemInstruction]. Throws
  /// [AiUnavailableException] when the AI cannot be reached.
  Future<String> generate({
    required String systemInstruction,
    required String prompt,
  });
}

/// Why the AI could not answer.
enum AiProblem {
  /// No internet connection.
  offline,

  /// The service refused or failed (e.g. a 4xx or 5xx reply, or App Check
  /// rejecting the request).
  error,

  /// The reply was blocked by a safety filter or empty.
  blocked,

  /// The AI service is overloaded or the free-tier rate limit was hit;
  /// trying again in a few minutes usually works.
  busy,
}

/// Thrown by an [AiClient] that could not get a reply.
class AiUnavailableException implements Exception {
  const AiUnavailableException(this.problem, [this.detail = '']);

  final AiProblem problem;

  /// For the debug log only; never shown to users.
  final String detail;

  @override
  String toString() => 'AiUnavailableException(${problem.name}) $detail';
}

/// [AiClient] that writes a short summary from the numbers in the prompt
/// itself, after [delay]. Used until Firebase AI Logic is set up, and in
/// tests; it never sends anything off the phone.
class FakeAiClient implements AiClient {
  FakeAiClient({this.delay = const Duration(seconds: 1)});

  final Duration delay;

  /// How many times [generate] was called.
  int calls = 0;

  @override
  Future<String> generate({
    required String systemInstruction,
    required String prompt,
  }) async {
    calls++;
    await Future<void>.delayed(delay);
    final data = jsonDecode(prompt.substring(prompt.indexOf('{')));
    return data is Map<String, dynamic>
        ? writeSummary(data)
        : throw const AiUnavailableException(AiProblem.blocked);
  }

  static const _monthsEn = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', //
    'August', 'September', 'October', 'November', 'December',
  ];
  static const _monthsMs = [
    'Januari', 'Februari', 'Mac', 'April', 'Mei', 'Jun', 'Julai', //
    'Ogos', 'September', 'Oktober', 'November', 'Disember',
  ];

  /// A summary of the anonymised attendance [data], as Gemini is asked to
  /// write it: only codes and the numbers given.
  static String writeSummary(Map<String, dynamic> data) {
    final malay = data['language'] == 'ms';
    final months = malay ? _monthsMs : _monthsEn;
    final className = data['class'];
    final [year, month] = (data['month'] as String).split('-');
    final monthName = '${months[int.parse(month) - 1]} $year';
    final rate = data['classRate'];
    final previous = data['previousClassRate'];

    final change = rate is num && previous is num
        ? ((rate - previous) * 10).round() / 10
        : null;
    final changeText = switch (change) {
      null => '',
      0 => malay ? ', sama seperti bulan lepas' : ', the same as last month',
      final double up when up > 0 =>
        malay
            ? ', naik $up mata berbanding bulan lepas'
            : ', up $up points from last month',
      final double down =>
        malay
            ? ', turun ${-down} mata berbanding bulan lepas'
            : ', down ${-down} points from last month',
    };

    final rates = {
      for (final row in data['students'] as List)
        (row as Map)['code']: row['rate'],
    };
    final low = [
      for (final code in data['lowAttendance'] as List)
        '$code (${rates[code]}%)',
    ];
    final lowText = low.isEmpty
        ? (malay ? 'Tiada murid di bawah 80%.' : 'No students are below 80%.')
        : (malay
              ? 'Murid di bawah 80%: ${low.join(', ')}.'
              : 'Students below 80%: ${low.join(', ')}.');

    final dates = [
      for (final date in data['topAbsenceDates'] as List)
        _dayMonth(date as String, months),
    ];
    final datesText = dates.isEmpty
        ? ''
        : (malay
              ? ' Ketidakhadiran paling banyak pada ${dates.join(', ')}.'
              : ' The most absences were on ${dates.join(', ')}.');

    return malay
        ? 'Pada $monthName, kadar kehadiran $className ialah $rate%'
              '$changeText. $lowText$datesText'
        : 'In $monthName, the attendance rate of $className was $rate%'
              '$changeText. $lowText$datesText';
  }

  /// "2026-10-21" as "21 October".
  static String _dayMonth(String date, List<String> months) {
    final [_, month, day] = date.split('-');
    return '${int.parse(day)} ${months[int.parse(month) - 1]}';
  }
}
