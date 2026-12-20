import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Gives the browser's App Check debug provider [token], in place of the
/// new token it would otherwise make for each browser and port. Must run
/// before App Check starts: Firebase reads `FIREBASE_APPCHECK_DEBUG_TOKEN`
/// then.
void useWebDebugToken(String token) {
  globalContext.setProperty('FIREBASE_APPCHECK_DEBUG_TOKEN'.toJS, token.toJS);
}
