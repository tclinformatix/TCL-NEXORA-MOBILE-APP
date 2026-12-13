import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

enum UpdateState {
  none,
  available,

  /// An update this app started is still going on (Android only).
  inProgress,
}

/// How one store says there is a newer version and gets it installed.
abstract class AppUpdater {
  /// Whether the store has an update page of its own to put over the app,
  /// without the user asking for it first.
  bool get hasStorePrompt;

  /// Throws when the store cannot answer (offline, not installed from it, ...).
  Future<UpdateState> check();

  /// Shows the store's own update page; returns when it has been closed.
  Future<void> prompt();

  /// What the "Update" button does.
  Future<void> update();

  /// Null where no update is enforced: debug builds, web and desktop.
  static AppUpdater? forPlatform() {
    if (kDebugMode || kIsWeb) return null;
    if (Platform.isAndroid) return PlayStoreUpdater();
    if (Platform.isIOS) return AppStoreUpdater();
    return null;
  }
}

/// Google Play in-app updates (see `AppUpdateChannel.kt`). Play goes by the
/// version code: any higher one released to the user's track counts.
class PlayStoreUpdater implements AppUpdater {
  static const channel = MethodChannel('com.tclinformatix.nexora/app_update');

  @override
  bool get hasStorePrompt => true;

  @override
  Future<UpdateState> check() async {
    final state = await channel.invokeMethod<String>('check');
    return UpdateState.values.byName(state!);
  }

  @override
  Future<void> prompt() async => _startImmediateUpdate();

  @override
  Future<void> update() async {
    if (await _startImmediateUpdate()) return;

    // Play refused the in-app flow (low storage, say): send them to the store.
    final info = await PackageInfo.fromPlatform();
    await launchUrl(
      Uri.https('play.google.com', '/store/apps/details', {
        'id': info.packageName,
      }),
      mode: LaunchMode.externalApplication,
    );
  }

  Future<bool> _startImmediateUpdate() async =>
      await channel.invokeMethod<bool>('startImmediateUpdate') ?? false;
}

/// iOS has no in-app update flow, so the App Store's public lookup is asked for
/// the released version and the user is sent to the store page.
///
/// Only the version name is published there, not the build number, and only a
/// newer one counts: a TestFlight or review build ahead of the store is let in.
class AppStoreUpdater implements AppUpdater {
  final http.Client _client;
  final String? _countryCode;
  Uri? _storePage;

  AppStoreUpdater({http.Client? client, String? countryCode})
    : _client = client ?? http.Client(),
      _countryCode =
          countryCode ?? PlatformDispatcher.instance.locale.countryCode;

  @override
  bool get hasStorePrompt => false;

  @override
  Future<UpdateState> check() async {
    final info = await PackageInfo.fromPlatform();

    // The lookup answers for one country's store (the US one if none is named),
    // so the device's region is tried first.
    final app =
        await _lookUp(info.packageName, _countryCode) ??
        (_countryCode == null ? null : await _lookUp(info.packageName, null));
    // Not on the App Store.
    if (app == null) return UpdateState.none;

    _storePage = Uri.parse(app['trackViewUrl'] as String);
    return isNewerVersion(app['version'] as String, info.version)
        ? UpdateState.available
        : UpdateState.none;
  }

  Future<Map<String, dynamic>?> _lookUp(
    String bundleId,
    String? country,
  ) async {
    final response = await _client
        .get(
          Uri.https('itunes.apple.com', '/lookup', {
            'bundleId': bundleId,
            'country': ?country?.toLowerCase(),
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw http.ClientException('App Store lookup: ${response.statusCode}');
    }
    final results = (jsonDecode(response.body) as Map)['results'] as List;
    return results.isEmpty ? null : results.first as Map<String, dynamic>;
  }

  @override
  Future<void> prompt() async {}

  @override
  Future<void> update() async {
    final page = _storePage;
    if (page == null) return;
    await launchUrl(page, mode: LaunchMode.externalApplication);
  }

  /// Compares dotted version names number by number: 1.10.0 is after 1.9.
  static bool isNewerVersion(String store, String installed) {
    List<int> parts(String version) =>
        version.split('.').map((part) => int.tryParse(part) ?? 0).toList();

    final a = parts(store);
    final b = parts(installed);
    for (var i = 0; i < a.length || i < b.length; i++) {
      final difference = (i < a.length ? a[i] : 0) - (i < b.length ? b[i] : 0);
      if (difference != 0) return difference > 0;
    }
    return false;
  }
}
