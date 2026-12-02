import 'dart:io';
import 'dart:math';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// What the sign-in and token-refresh calls carry so the server knows where to
/// push to: `fcm_token`, `device_type`, `device_id`, `device_name`,
/// `app_version`.
///
/// The server ties the token to the login session the call belongs to, and
/// switches it off when that session ends, so there is nothing to undo at
/// sign-out beyond logging out.
abstract class DeviceRegistration {
  /// The device fields to send; empty when this device cannot receive pushes
  /// (no Firebase project, no token yet). Never throws and never waits long:
  /// signing in must not depend on it.
  Future<Map<String, String>> payload();

  /// The server accepted [sent] with a successful call.
  void confirmed(Map<String, String> sent);
}

/// The install this app runs in: an id that survives sign-outs (so a rotated
/// push token replaces its predecessor on the server instead of leaving a stale
/// row behind) and the names the server shows for the device.
class DeviceIdentity {
  static const String _idKey = 'device_install_id';

  final Future<String?> Function() _readId;
  final Future<void> Function(String id) _writeId;
  final Future<String> Function()? _name;
  final Future<String> Function()? _version;
  final String Function()? _platform;
  String? _id;

  /// The id is kept in secure storage unless [readId] and [writeId] say where
  /// else (a test).
  DeviceIdentity({
    Future<String?> Function()? readId,
    Future<void> Function(String id)? writeId,
    Future<String> Function()? name,
    Future<String> Function()? version,
    String Function()? platform,
  }) : _readId =
           readId ?? (() => const FlutterSecureStorage().read(key: _idKey)),
       _writeId =
           writeId ??
           ((id) => const FlutterSecureStorage().write(key: _idKey, value: id)),
       _name = name,
       _version = version,
       _platform = platform;

  /// `device_type` as the server spells it.
  String get platform =>
      _platform?.call() ??
      (kIsWeb
          ? 'web'
          : Platform.isIOS
          ? 'ios'
          : 'android');

  Future<Map<String, String>> describe() async => {
    'device_type': platform,
    'device_id': await installId(),
    'device_name': await _deviceName(),
    'app_version': await _appVersion(),
  };

  Future<String> installId() async {
    final known = _id ?? await _readId();
    if (known != null && known.isNotEmpty) return _id = known;
    final bytes = Random.secure();
    final fresh = List.generate(
      16,
      (_) => bytes.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await _writeId(fresh);
    return _id = fresh;
  }

  Future<String> _deviceName() async {
    if (_name != null) return _name();
    try {
      final info = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final android = await info.androidInfo;
        return '${android.manufacturer} ${android.model}'.trim();
      }
      if (Platform.isIOS) return (await info.iosInfo).name;
    } on Object {
      // The name is a nicety; a device that will not give it is still a device.
    }
    return 'Unknown device';
  }

  Future<String> _appVersion() async {
    if (_version != null) return _version();
    try {
      final info = await PackageInfo.fromPlatform();
      return '${info.version}+${info.buildNumber}';
    } on Object {
      return '';
    }
  }
}
