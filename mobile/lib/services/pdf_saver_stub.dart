import 'dart:typed_data';

Future<String> savePdfBytes(Uint8List bytes, String filename) async {
  return 'PDF siap (${bytes.length} byte) untuk $filename';
}
