import 'dart:io';

import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

/// Every path_provider folder, under one temporary root.
class TempFolders extends PathProviderPlatform {
  final String root;

  TempFolders(this.root);

  String _sub(String name) =>
      (Directory('$root/$name')..createSync(recursive: true)).path;

  @override
  Future<String?> getTemporaryPath() async => _sub('temp');

  @override
  Future<String?> getApplicationSupportPath() async => _sub('support');

  @override
  Future<String?> getApplicationDocumentsPath() async => _sub('documents');

  @override
  Future<String?> getApplicationCachePath() async => _sub('cache');

  @override
  Future<String?> getDownloadsPath() async => _sub('downloads');
}
