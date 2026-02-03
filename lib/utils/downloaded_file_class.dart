import 'package:flutter/foundation.dart';

class DownloadedFile {
  final Uint8List bytes;
  final String filename;
  final String? contentType;

  const DownloadedFile({
    required this.bytes,
    required this.filename,
    this.contentType,
  });
}