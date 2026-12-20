/// The team's shared App Check debug token, so the real AI (FR-AI-01) works
/// in every debug build with no setup: F5 in VS Code, `flutter run`, on
/// Chrome, an emulator or a phone (docs/dev/app-check-setup.md).
///
/// It is registered in the Firebase console (Security → App Check → Apps →
/// Manage debug tokens) under the Android, Web and iOS apps. Release builds
/// never use it: they prove themselves with Play Integrity / DeviceCheck.
///
/// Anyone who has this token can use the project's Gemini quota, so it may
/// only live in a **private** repository. If it leaks, or when the project
/// ends, delete it in the console and register a new one here.
/// `--dart-define=APPCHECK_DEBUG_TOKEN=...` uses another token instead.
library;

export 'app_check_debug_token_stub.dart'
    if (dart.library.js_interop) 'app_check_debug_token_web.dart';

/// The debug token in use.
const appCheckDebugToken = String.fromEnvironment(
  'APPCHECK_DEBUG_TOKEN',
  defaultValue: 'FC3A15DB-18AD-4E3F-ACBF-57EDA60E23C5',
);

/// [appCheckDebugToken], or null when it was set to empty
/// (`--dart-define=APPCHECK_DEBUG_TOKEN=`): each device then makes up its
/// own token, to be registered.
String? get appCheckDebugTokenOrNull =>
    appCheckDebugToken.isEmpty ? null : appCheckDebugToken;
