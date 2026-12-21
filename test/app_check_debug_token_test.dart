import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/app_check_debug_token.dart';

/// A UUID-like value, i.e. what a Firebase debug token looks like.
final _uuid = RegExp(
  '[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-'
  '[0-9A-Fa-f]{12}',
);

void main() {
  test('with nothing defined (as in CI, no .env) there is no token', () {
    expect(appCheckDebugToken, isEmpty);
    expect(appCheckDebugTokenOrNull, isNull);
  });

  test('no token is written in the code (the repository is public)', () {
    for (final path in [
      'lib/core/app_check_debug_token.dart',
      '.vscode/launch.json',
      '.env.example',
    ]) {
      final file = File(path);
      if (!file.existsSync()) continue;
      expect(
        _uuid.hasMatch(file.readAsStringSync()),
        isFalse,
        reason: '$path must not contain an App Check debug token',
      );
    }
  });

  test('only token-shaped values are used; the placeholder is not', () {
    // Built here, so no UUID-like text sits in the repository.
    final shaped = ['0' * 8, '0' * 4, '0' * 4, '0' * 4, '0' * 12].join('-');
    expect(looksLikeDebugToken(shaped), isTrue);
    expect(looksLikeDebugToken('paste-the-team-token-here'), isFalse);
    expect(looksLikeDebugToken(''), isFalse);
  });

  test('setting the web token is harmless off the web', () {
    expect(() => useWebDebugToken('not-a-real-token'), returnsNormally);
  });
}
