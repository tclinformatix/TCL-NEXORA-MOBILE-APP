import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../config/app_config.dart';
import 'platform_capabilities.dart';

/// A newer build of the app, and where to get it.
class AppUpdate {
  final String version;
  final int build;
  final Uri url;

  const AppUpdate({
    required this.version,
    required this.build,
    required this.url,
  });
}

/// Looks for a newer build on the downloads site, for installs no store
/// updates (Windows, and Linux outside a snap).
///
/// The site's `{channel}.json`, written by the release workflows:
/// `{"version": "1.2.0", "build": 1042, "linux": {"url": "…"}, "windows": {"url": "…"}}`
class AppUpdateService {
  final Dio _dio;
  final PlatformCapabilities _capabilities;
  final String _origin;
  final String _channel;
  final String _os;
  final Future<int?> Function() _build;

  /// The arguments default to the running app's own; tests pass them.
  AppUpdateService({
    Dio? dio,
    PlatformCapabilities? capabilities,
    String? origin,
    String? channel,
    String? os,
    Future<int?> Function()? build,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 10),
             ),
           ),
       _capabilities = capabilities ?? PlatformCapabilities.current,
       _origin = origin ?? AppConfig.downloadsOrigin,
       _channel = channel ?? AppConfig.updateChannel,
       _os = os ?? (kIsWeb ? 'web' : Platform.operatingSystem),
       _build = build ?? _runningBuild;

  static Future<int?> _runningBuild() async =>
      int.tryParse((await PackageInfo.fromPlatform()).buildNumber);

  /// The newer build, or null when there is none or it cannot be told: a
  /// failed check must never get in the user's way.
  Future<AppUpdate?> check() async {
    if (!_capabilities.updatesItself || _origin.isEmpty) return null;
    try {
      final running = await _build();
      if (running == null) return null;
      final response = await _dio.get<Map<String, dynamic>>(
        '$_origin/$_channel.json',
      );
      final body = response.data;
      final build = body?['build'];
      final forOs = body?[_os];
      if (body == null || build is! int || build <= running) return null;
      final url = Uri.tryParse(forOs is Map ? '${forOs['url']}' : '');
      // Only a file of the downloads site itself: the manifest must not be
      // able to send the user anywhere else.
      if (url == null ||
          url.scheme != 'https' ||
          url.host != Uri.parse(_origin).host) {
        return null;
      }
      return AppUpdate(version: '${body['version']}', build: build, url: url);
    } on Object catch (error) {
      debugPrint('Update check failed: $error');
      return null;
    }
  }
}
