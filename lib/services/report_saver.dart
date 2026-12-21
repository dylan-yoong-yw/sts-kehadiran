/// Saves a generated file for the user: a download in the browser, the
/// share sheet on a phone (to keep it in Files or Drive, or send it).
library;

export 'report_saver_io.dart'
    if (dart.library.js_interop) 'report_saver_web.dart';
