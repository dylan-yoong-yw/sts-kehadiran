import 'dart:async';

import 'package:flutter/foundation.dart';

/// What happened to a teacher's change (NFR-SUS-03).
enum SaveResult {
  /// The server has it. Show "Sent".
  sent,

  /// Saved on this phone; Firestore sends it when the phone is back online.
  /// Show "Saved offline - will send when you're back online".
  queued,
}

/// What to tell the user once a change is saved: [sent] (e.g. "Class
/// added."), or that it waits to be sent while the phone is offline.
String savedMessage(SaveResult result, {required String sent}) =>
    switch (result) {
      SaveResult.sent => sent,
      SaveResult.queued => "Saved offline - will send when you're back online",
    };

/// How long to wait for the server before reporting [SaveResult.queued].
const defaultSendWait = Duration(seconds: 3);

/// Waits up to [wait] for the server to confirm [write].
///
/// Firestore applies a write to the phone's copy at once and only completes
/// its Future when the server has it, which offline can take hours. So
/// this reports [SaveResult.sent] if the server confirms in time, otherwise
/// [SaveResult.queued]. An error within [wait] (e.g. refused by the rules)
/// is thrown; a later one is only logged, and Firestore then undoes the
/// change on the phone, so listeners show the server's version again.
Future<SaveResult> sendOrQueue(
  Future<void> write, {
  Duration wait = defaultSendWait,
}) async {
  try {
    await write.timeout(wait);
    return SaveResult.sent;
  } on TimeoutException {
    unawaited(
      write.catchError(
        (Object error) => debugPrint('Queued change was refused: $error'),
      ),
    );
    return SaveResult.queued;
  }
}
