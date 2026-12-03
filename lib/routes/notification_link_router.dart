import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../services/api_service.dart';
import '../services/push/push_payload.dart';
import 'app_links.dart';
import 'app_navigation.dart';
import 'app_routes.dart';

/// Takes the user to what a notification is about: the page its web link names,
/// the not-found screen when the app has no such page, or the notifications
/// screen when the notification links nowhere.
///
/// A tap can come at any time: with the app in front, in the background, or
/// closed, in which case the app is still starting (splash, sign-in) and has no
/// page to push onto. So a tap only leaves a pending target here; it is carried
/// out as soon as a session is on screen, which [AppNavigation.launch] announces
/// with [consumePending]. A target that nobody could act on for
/// [pendingLifetime] is dropped, so a notification tapped yesterday does not
/// open itself at the next sign-in.
class NotificationLinkRouter {
  NotificationLinkRouter._();

  static const Duration pendingLifetime = Duration(minutes: 15);

  static ({PushPayload payload, DateTime at})? _pending;

  /// For tests.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// A notification was opened from the tray: mark it read.
  static void Function(PushPayload payload)? onOpened;

  /// Saves a prepared file the server linked (a finished report). Null while
  /// nothing can.
  static Future<void> Function(Uri uri)? downloadHandler;

  static bool get hasPending => _pending != null;

  /// A session is on screen: the stack has a destination and there is a
  /// navigator to push onto.
  static bool get _ready =>
      AppRoutes.navigatorKey.currentState != null && AppNavigation.isLaunched;

  /// The user tapped [payload] in the tray (or a banner the app showed).
  static void open(PushPayload payload) {
    _pending = (payload: payload, at: clock());
    consumePending();
  }

  /// Carries out the pending tap if the app is ready for it; otherwise it waits.
  static void consumePending() {
    final pending = _pending;
    if (pending == null || !_ready) return;
    _pending = null;
    if (clock().difference(pending.at) > pendingLifetime) return;
    onOpened?.call(pending.payload);
    if (!openLink(pending.payload.link)) showList();
  }

  /// For [AppNavigation.launch]: the new session may only have a page after the
  /// next frame.
  static void consumePendingAfterLaunch() {
    if (_pending == null) return;
    SchedulerBinding.instance.addPostFrameCallback((_) => consumePending());
  }

  /// Forgets a tap nobody acted on: on sign-out, when it belonged to someone
  /// else.
  static void clearPending() => _pending = null;

  /// Opens the page [link] names; a link the app has no page for opens the
  /// not-found screen, as the drawer does for a feature without one. False
  /// when there is no link, nothing could take a download, or no session is on
  /// screen.
  static bool openLink(String? link) {
    if (!_ready) return false;
    final target = AppLinks.resolve(
      link,
      apiHost: Uri.parse(BackendConfig.apiBaseUrl(BackendSource.hrm)).host,
    );
    switch (target) {
      case PageLink(:final route, :final arguments, :final detail):
        if (detail) {
          // Over what is on screen: back returns to it.
          AppRoutes.navigatorKey.currentState?.pushNamed(
            route,
            arguments: arguments,
          );
        } else {
          AppNavigation.switchTo(route, args: arguments);
        }
        return true;
      case DownloadLink(:final uri):
        final handler = downloadHandler;
        if (handler == null) return false;
        unawaited(handler(uri));
        return true;
      case null:
        if (link == null || link.trim().isEmpty) return false;
        AppNavigation.switchTo(
          AppRoutes.notFound,
          args: const {'title': 'Page Not Found'},
        );
        return true;
    }
  }

  /// The notifications screen, which shows the message itself.
  static void showList() {
    if (!_ready) return;
    AppNavigation.switchTo(AppRoutes.notifications);
  }
}
