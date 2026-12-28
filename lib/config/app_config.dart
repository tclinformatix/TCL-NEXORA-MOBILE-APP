import 'package:flutter/foundation.dart';

/// The environment a build talks to, fixed at build time.
///
/// Values come from `--dart-define-from-file=config/<env>.json` (see
/// `config/README.md`). A build given none behaves as the app always has: a
/// release build uses production, a debug build the developer's local servers.
abstract final class AppConfig {
  static const String _flavor = String.fromEnvironment('FLAVOR');

  /// `prod`, `staging` or `dev`.
  static String get flavor =>
      _flavor.isNotEmpty ? _flavor : (kReleaseMode ? 'prod' : 'dev');

  static bool get isProd => flavor == 'prod';
  static bool get isStaging => flavor == 'staging';

  /// Origins of the backends, without `/api`. Empty: not set by the build.
  static const String hrmApiOrigin = String.fromEnvironment('HRM_API_ORIGIN');
  static const String erpApiOrigin = String.fromEnvironment('ERP_API_ORIGIN');
  static const String aiApiOrigin = String.fromEnvironment('AI_API_ORIGIN');

  /// The site direct installs (Windows, Linux) are downloaded from; empty: the
  /// app does not look for updates. [updateChannel] is `stable`, `beta` or
  /// `staging`.
  static const String downloadsOrigin = String.fromEnvironment(
    'DOWNLOADS_ORIGIN',
  );
  static const String updateChannel = String.fromEnvironment(
    'UPDATE_CHANNEL',
    defaultValue: 'stable',
  );

  /// The LAN address of the developer's machine, for a debug build on a
  /// physical Android device. Empty: the built-in default.
  static const String devLanHost = String.fromEnvironment('DEV_LAN_HOST');
}
