import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import 'app_update_service.dart';

/// The oldest version still allowed, from a static file on the website:
///
/// ```json
/// {"android": {"minimumBuild": 5}, "ios": {"minimumVersion": "1.1.0"}}
/// ```
///
/// It is for what the stores cannot say: Play reports "no update" to a device
/// too old for the new release.
class VersionPolicy {
  static final Uri url = Uri.https(
    'site.tclinformatix.com',
    '/app-version.json',
  );

  final http.Client _client;
  final FlutterSecureStorage _storage;

  VersionPolicy({
    http.Client? client,
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _client = client ?? http.Client(),
       _storage = storage;

  /// Never throws: with no minimum known, the app is allowed.
  Future<bool> isBelowMinimum() async {
    try {
      final ios = defaultTargetPlatform == TargetPlatform.iOS;
      final minimum = await _minimum(ios);
      if (minimum == null) return false;

      final info = await PackageInfo.fromPlatform();
      if (ios) {
        return AppStoreUpdater.isNewerVersion(minimum, info.version);
      }
      final installed = int.tryParse(info.buildNumber);
      final required = int.tryParse(minimum);
      return installed != null && required != null && installed < required;
    } catch (e) {
      debugPrint('Version policy: $e');
      return false;
    }
  }

  /// From the file, or as last read from it while it cannot be.
  Future<String?> _minimum(bool ios) async {
    final key = ios ? 'minimum_version_ios' : 'minimum_version_android';
    try {
      final response = await _client
          .get(url)
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        throw http.ClientException('${response.statusCode}', url);
      }
      final file = jsonDecode(response.body) as Map;
      final platform = file[ios ? 'ios' : 'android'] as Map?;
      final minimum = platform?[ios ? 'minimumVersion' : 'minimumBuild']
          ?.toString();
      // Writing null removes the key.
      await _storage.write(key: key, value: minimum);
      return minimum;
    } catch (e) {
      debugPrint('Version policy: $e');
      return _storage.read(key: key);
    }
  }
}
