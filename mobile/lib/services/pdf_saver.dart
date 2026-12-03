import 'dart:typed_data';

import 'package:hris_mobile/services/pdf_saver_stub.dart'
    if (dart.library.html) 'package:hris_mobile/services/pdf_saver_web.dart'
    if (dart.library.io) 'package:hris_mobile/services/pdf_saver_io.dart'
    as impl;

Future<String> savePdfBytes(Uint8List bytes, String filename) =>
    impl.savePdfBytes(bytes, filename);
