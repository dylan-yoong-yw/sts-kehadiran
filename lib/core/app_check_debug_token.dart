/// The team's App Check debug token, so the real AI (FR-AI-01) works in
/// debug builds without registering each device: F5 in VS Code on Chrome,
/// an emulator or a phone (docs/dev/app-check-setup.md).
///
/// It comes from your local, git-ignored `.env` file, which the shared
/// VS Code launch configurations pass with `--dart-define-from-file=.env`.
/// The repository is public, so a token must never be written here or
/// anywhere else in git: anyone with it could use the project's Gemini
/// quota. (test/app_check_debug_token_test.dart fails if one is.)
///
/// With no `.env`, or with the `.env.example` placeholder still in it,
/// there is no token: each device then makes up its own, which must be
/// registered in the Firebase console, as before. Release builds never use
/// a debug token: they prove themselves with Play Integrity / DeviceCheck.
library;

export 'app_check_debug_token_stub.dart'
    if (dart.library.js_interop) 'app_check_debug_token_web.dart';

/// The token given at build time; empty when none was.
const appCheckDebugToken = String.fromEnvironment('APPCHECK_DEBUG_TOKEN');

/// [appCheckDebugToken] when it looks like a real token (Firebase's debug
/// tokens are UUIDs), else null, so a missing or placeholder value falls
/// back to the device's own token instead of failing every request.
String? get appCheckDebugTokenOrNull =>
    looksLikeDebugToken(appCheckDebugToken) ? appCheckDebugToken : null;

/// Whether [value] has the shape of a Firebase debug token (a UUID).
bool looksLikeDebugToken(String value) => _tokenShape.hasMatch(value.trim());

final _tokenShape = RegExp(
  r'^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$',
);
