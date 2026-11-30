import 'dart:typed_data';
import 'file_saver_stub.dart'
    if (dart.library.html) 'file_saver_web.dart'
    if (dart.library.io) 'file_saver_io.dart';

/// Platform-aware file save helper for exported PDF/JSON reports.
Future<String> saveExportedBytes(Uint8List bytes, String filename) {
  return saveBytesImpl(bytes, filename);
}
