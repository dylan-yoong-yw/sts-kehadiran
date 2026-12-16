/// Checks an AI reply against the data it was written from, before anything
/// is shown or saved (NFR-AI-05: 100% of numbers in a shown summary match
/// the app's counts). An unchecked reply is discarded (FR-AI-03).
abstract final class SummaryValidator {
  static final _code = RegExp(r'\bS\d{2,}\b');
  static final _number = RegExp(r'\d+(?:[.,]\d+)?');

  /// Whether every number in [reply] is one the app gave in [payload], and
  /// the class attendance rate appears.
  static bool isValid(String reply, Map<String, Object?> payload) {
    final allowed = allowedNumbers(payload);
    final numbers = [
      for (final match in _number.allMatches(reply.replaceAll(_code, ' ')))
        double.parse(match[0]!.replaceAll(',', '.')),
    ];
    if (!numbers.every((n) => allowed.any((a) => (a - n).abs() < 0.001))) {
      return false;
    }
    final rate = payload['classRate'];
    return rate is! num ||
        numbers.any((n) => (n - rate.toDouble()).abs() < 0.001);
  }

  /// Every number the reply may contain: the counts and rates in
  /// [payload], the parts of its dates and month, digits in the class name,
  /// the change from last month, the number of students listed, and the
  /// 80% threshold the AI is asked about.
  static Set<double> allowedNumbers(Map<String, Object?> payload) {
    final allowed = <double>{80};
    void collect(Object? value) {
      switch (value) {
        case num n:
          allowed.add(n.toDouble());
        case String text:
          for (final match in _number.allMatches(text.replaceAll(_code, ' '))) {
            allowed.add(double.parse(match[0]!.replaceAll(',', '.')));
          }
        case Map<Object?, Object?> map:
          map.keys.forEach(collect);
          map.values.forEach(collect);
        case List<Object?> list:
          list.forEach(collect);
          allowed.add(list.length.toDouble());
      }
    }

    collect(payload);
    final rate = payload['classRate'];
    final previous = payload['previousClassRate'];
    if (rate is num && previous is num) {
      allowed.add(((rate - previous).abs() * 10).round() / 10);
    }
    return allowed;
  }
}
