import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Opens the phone's share sheet with the file, so the user can save it
/// (Files, Drive) or send it (email, WhatsApp).
Future<void> saveReportFile(
  Uint8List bytes,
  String fileName,
  String mimeType,
) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, mimeType: mimeType, name: fileName)],
      fileNameOverrides: [fileName],
      subject: fileName,
    ),
  );
}
