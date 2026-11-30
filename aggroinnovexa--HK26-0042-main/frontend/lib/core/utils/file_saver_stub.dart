import 'dart:typed_data';

Future<String> saveBytesImpl(Uint8List bytes, String filename) async {
  return 'Exported $filename (${bytes.length} bytes).';
}
