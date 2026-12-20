import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/app_check_debug_token.dart';

void main() {
  test('debug builds have the team token, so the AI needs no setup', () {
    expect(appCheckDebugTokenOrNull, isNotNull);
    expect(appCheckDebugToken, matches(RegExp(r'^[0-9A-F-]{36}$')));
  });

  test('setting the web token is harmless off the web', () {
    expect(() => useWebDebugToken('not-a-real-token'), returnsNormally);
  });
}
