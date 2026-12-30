import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

/// Turns a picked file into a multipart part, from its bytes on web and its path
/// elsewhere.
Future<MultipartFile> toMultipartFile(PlatformFile file) async {
  final filename = file.name;
  if (kIsWeb) {
    final bytes = await file.readAsBytes();

    return MultipartFile.fromBytes(bytes, filename: filename);
  }
  final path = file.path;
  if (path == null || path.isEmpty) {
    throw Exception('Unable to read the selected file: $filename');
  }
  return MultipartFile.fromFile(path, filename: filename);
}
