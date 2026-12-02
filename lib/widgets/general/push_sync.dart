import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/authProviders/auth_provider.dart';
import '../../providers/notificationProviders/notifications_provider.dart';
import '../../routes/notification_link_router.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../services/push/push_service.dart';
import 'show_toast_message.dart';

/// Ties push notifications to the signed-in session, for as long as it lasts.
///
/// - Keeps the server told this device's push token: after signing in (the
///   sign-in itself carries it, this covers a token that was not there yet), when
///   the token changes, and when the app comes back to the front.
/// - Keeps the bell's unread count current at the same moments.
/// - Marks a notification read when it is opened from the tray, and saves a
///   file a notification links to.
///
/// Without a [PushService] (a test, a build with no Firebase project) only the
/// unread count is kept.
class PushSync extends StatefulWidget {
  final Widget child;

  const PushSync({super.key, required this.child});

  @override
  State<PushSync> createState() => _PushSyncState();
}

class _PushSyncState extends State<PushSync> with WidgetsBindingObserver {
  late final AuthProvider _auth;
  late final ApiService _api;
  late final PushService? _push;
  late final NotificationsProvider? _notifications;
  late final DownloadManager? _downloads;

  bool _wasAuthenticated = false;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthProvider>();
    _api = context.read<ApiService>();
    _push = context.read<PushService?>();
    _notifications = context.read<NotificationsProvider?>();
    _downloads = context.read<DownloadManager?>();

    _push?.onTokenChanged = _syncRegistration;
    NotificationLinkRouter.onOpened = (payload) {
      final id = payload.userNotificationId;
      if (id != null) unawaited(_notifications?.markReadIds([id]));
    };
    NotificationLinkRouter.downloadHandler = _download;

    _auth.addListener(_onAuthChanged);
    WidgetsBinding.instance.addObserver(this);
    _onAuthChanged();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth.removeListener(_onAuthChanged);
    _push?.onTokenChanged = null;
    NotificationLinkRouter.onOpened = null;
    NotificationLinkRouter.downloadHandler = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _auth.isAuthenticated) {
      _refresh();
    }
  }

  void _onAuthChanged() {
    final signedIn = _auth.isAuthenticated;
    if (signedIn && !_wasAuthenticated) _refresh();
    _wasAuthenticated = signedIn;
  }

  void _refresh() {
    unawaited(_syncRegistration());
    unawaited(_notifications?.loadUnreadCount());
  }

  /// Tells the server this install's token if it has not heard it yet. The
  /// token rides on a token refresh, which is also what registers it.
  Future<void> _syncRegistration() async {
    final push = _push;
    if (push == null || _syncing || !_auth.isAuthenticated) return;
    _syncing = true;
    try {
      if (await push.registrationStale()) await _api.refreshSession();
    } finally {
      _syncing = false;
    }
  }

  Future<void> _download(Uri uri) async {
    final downloads = _downloads;
    if (downloads == null) return;
    final name = uri.pathSegments.isEmpty ? 'download' : uri.pathSegments.last;
    try {
      await downloads.downloadFileToDownloads(
        url: uri.toString(),
        fileName: name.contains('.') ? name : 'report.xlsx',
      );
    } on Object {
      CustomToast.showToast(
        'The file could not be downloaded.',
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
