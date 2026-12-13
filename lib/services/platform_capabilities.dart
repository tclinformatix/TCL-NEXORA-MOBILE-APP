import 'dart:io';

import 'package:flutter/foundation.dart';

/// What the device the app runs on can do, in one place: the plugins behind
/// these features do not all support every platform.
class PlatformCapabilities {
  /// Firebase push: no Windows or Linux support.
  final bool push;

  /// Sending the app to the background from code: Android only.
  final bool minimize;

  /// A notification whose progress bar updates in place. Elsewhere each update
  /// would be a new pop-up.
  final bool progressNotifications;

  /// Installed from a download, so nothing else will update it: Windows, and
  /// Linux outside a snap (snapd updates snaps).
  final bool updatesItself;

  const PlatformCapabilities({
    this.push = false,
    this.minimize = false,
    this.progressNotifications = false,
    this.updatesItself = false,
  });

  /// [os] is `Platform.operatingSystem`.
  factory PlatformCapabilities.of(
    String os, {
    bool web = false,
    bool snap = false,
  }) => web
      ? const PlatformCapabilities()
      : PlatformCapabilities(
          push: os == 'android' || os == 'ios' || os == 'macos',
          minimize: os == 'android',
          progressNotifications: os == 'android',
          updatesItself: os == 'windows' || (os == 'linux' && !snap),
        );

  static final PlatformCapabilities current = kIsWeb
      ? const PlatformCapabilities()
      : PlatformCapabilities.of(
          Platform.operatingSystem,
          snap: Platform.environment.containsKey('SNAP'),
        );
}
