import 'dart:io';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:open_filex_plus/open_filex_plus.dart';

import '../theme/app_theme.dart';
import 'platform_capabilities.dart';
import 'push/push_payload.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin;
  final Future<OpenResult> Function(String path, {String? type}) _open;

  static const MethodChannel _platformFilesChannel = MethodChannel('com.tclinformatix.nexora/files');

  /// The channel the server's pushes name (`channel_id: 'default'`), and the one
  /// the app shows them on while it is in front. It has to exist on the device
  /// before a push arrives, or Android files the push under a quiet default.
  static const String pushChannelId = 'default';
  static const String pushChannelName = 'Notifications';
  static const String pushChannelDescription =
      'Approvals, requests and announcements from your organisation';

  /// Called when a notification the app showed for a push is tapped.
  Future<void> Function(PushPayload payload)? onPushTapped;

  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    Future<OpenResult> Function(String path, {String? type})? openFile,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _open = openFile ?? ((path, {type}) => OpenFilex.open(path, type: type));

  Future<void> initialize() async {
    const androidSettings = AndroidInitializationSettings('@drawable/ic_stat_notification');
    const iosSettings = DarwinInitializationSettings();

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
      macOS: iosSettings,
      linux: LinuxInitializationSettings(defaultActionName: 'Open'),
      windows: WindowsInitializationSettings(
        appName: 'Nexora',
        appUserModelId: 'TCLInformatix.Nexora',
        // Fixed for good: Windows finds the app by it when a notification is
        // clicked.
        guid: '6d1f0f0b-8f0a-4a55-9c39-1a7c1f6e2b94',
      ),
    );

    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) async {
        final payload = response.payload;
        if (payload == null || payload.isEmpty) return;
        final push = PushPayload.decode(payload);
        if (push != null) {
          await onPushTapped?.call(push);
          return;
        }
        String path = payload;
        String? type;

        try {
          final decoded = jsonDecode(payload);
          if (decoded is Map) {
            final p = decoded['path'];
            final t = decoded['type'];
            if (p is String && p.isNotEmpty) path = p;
            if (t is String && t.isNotEmpty) type = t;
          }
        } catch (_) {
          type = _inferMimeTypeFromPath(path);
        }

        await _openFile(path, type: type);
      },
    );

    if (!kIsWeb && Platform.isAndroid) {
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        'downloads',
        'Downloads',
        description: 'Download progress and completion notifications',
        importance: Importance.max,
      );

      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(channel);
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          pushChannelId,
          pushChannelName,
          description: pushChannelDescription,
          importance: Importance.max,
        ),
      );
    }
  }

  /// Puts a push notification in the system tray, as the system itself does
  /// for one that arrives while the app is away. Tapping it reaches
  /// [onPushTapped] with [payload].
  Future<void> showPush(PushPayload payload) async {
    final body = payload.body;
    final androidDetails = AndroidNotificationDetails(
      pushChannelId,
      pushChannelName,
      channelDescription: pushChannelDescription,
      importance: Importance.max,
      priority: Priority.high,
      icon: 'ic_stat_notification',
      color: AppTheme.primaryColor,
      category: AndroidNotificationCategory.message,
      autoCancel: true,
      // A long message opens out in the shade instead of being cut off.
      styleInformation: BigTextStyleInformation(body),
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
      presentBadge: true,
    );
    await _plugin.show(
      id: payload.localId,
      title: payload.title,
      body: body,
      notificationDetails: NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      macOS: iosDetails,
      ),
      payload: payload.encode(),
    );
  }

  /// The push the app was started by, when the user opened it from one of the
  /// notifications [showPush] posted; null for any other start.
  Future<PushPayload?> launchPush() async {
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp != true) return null;
      return PushPayload.decode(details?.notificationResponse?.payload);
    } on Object catch (error) {
      debugPrint('NotificationService.launchPush: $error');
      return null;
    }
  }

  /// Takes every notification of the app out of the tray: after sign-out, when
  /// they belong to someone who is no longer here.
  Future<void> cancelAll() async {
    try {
      await _plugin.cancelAll();
    } on Object catch (error) {
      debugPrint('NotificationService.cancelAll: $error');
    }
  }

  bool _permissionsAsked = false;

  /// Asks to show notifications, the first time it is called while the app
  /// runs: from the first page of a session, when the user knows what the app
  /// is, never before signing in.
  Future<void> requestPermissionsOnce() async {
    if (_permissionsAsked) return;
    _permissionsAsked = true;
    try {
      await requestPermissions();
    } on Object catch (error) {
      debugPrint('NotificationService.requestPermissions: $error');
    }
  }

  Future<void> requestPermissions() async {
    if (!kIsWeb && Platform.isIOS) {
      final iosPlugin = _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      await iosPlugin?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return;
    }

    if (!kIsWeb && Platform.isAndroid) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
    }
  }

  Future<void> showDownloadProgress({
    required int id,
    required String title,
    required int progress,
    required int maxProgress,
  }) async {
    if (!PlatformCapabilities.current.progressNotifications) return;
    final androidDetails = AndroidNotificationDetails(
      'downloads',
      'Downloads',
      channelDescription: 'Download progress and completion notifications',
      importance: Importance.max,
      priority: Priority.max,
      onlyAlertOnce: true,
      showProgress: true,
      maxProgress: maxProgress,
      progress: progress,
      ongoing: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: false,
      presentSound: false,
      presentBadge: false,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
      macOS: iosDetails,
    );

    await _plugin.show(id: id, title: title, body: '$progress%', notificationDetails: details);
  }

  Future<void> showDownloadIndeterminate({
    required int id,
    required String title,
  }) async {
    if (!PlatformCapabilities.current.progressNotifications) return;
    const androidDetails = AndroidNotificationDetails(
      'downloads',
      'Downloads',
      channelDescription: 'Download progress and completion notifications',
      importance: Importance.max,
      priority: Priority.max,
      onlyAlertOnce: true,
      showProgress: true,
      indeterminate: true,
      ongoing: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: false,
      presentSound: false,
      presentBadge: false,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
      macOS: iosDetails,
    );

    await _plugin.show(id: id, title: title, body: 'Downloading...', notificationDetails: details);
  }

  Future<void> showDownloadCompleted({
    required int id,
    required String title,
    required String body,
    required String filePath,
    String? mimeType,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'downloads',
      'Downloads',
      channelDescription: 'Download progress and completion notifications',
      importance: Importance.max,
      priority: Priority.max,
      ongoing: false,
      autoCancel: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
      presentBadge: false,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
      macOS: iosDetails,
    );

    final payload = jsonEncode({
      'path': filePath,
      'type': mimeType,
    });

    await _plugin.show(id: id, title: title, body: body, notificationDetails: details, payload: payload);
  }

  Future<void> showDownloadFailed({
    required int id,
    required String title,
    required String body,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'downloads',
      'Downloads',
      channelDescription: 'Download progress and completion notifications',
      importance: Importance.max,
      priority: Priority.max,
      ongoing: false,
      autoCancel: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
      presentBadge: false,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
      macOS: iosDetails,
    );

    await _plugin.show(id: id, title: title, body: body, notificationDetails: details);
  }

  Future<void> cancel(int id) => _plugin.cancel(id: id);

  String? _inferMimeTypeFromPath(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.pdf')) return 'application/pdf';
    if (p.endsWith('.xlsx')) return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    if (p.endsWith('.xls')) return 'application/vnd.ms-excel';
    if (p.endsWith('.csv')) return 'text/csv';
    return null;
  }

  Future<void> _openFile(String path, {String? type}) async {
    debugPrint('NotificationService._openFile: path=$path type=$type');
    try {
      if (!kIsWeb && Platform.isAndroid) {
        debugPrint('NotificationService: using Android native openUri');
        final ok = await _platformFilesChannel.invokeMethod<bool>(
          'openUri',
          {
            'uri': path,
            'mimeType': type ?? '*/*',
          },
        );

        if (ok == true) return;
        throw Exception('Android open failed');
      }

      final result = await _open(path, type: type);
      if (result.type != ResultType.done) {
        debugPrint('OpenFilex failed: ${result.type} ${result.message}');

        const androidDetails = AndroidNotificationDetails(
          'downloads',
          'Downloads',
          channelDescription: 'Download progress and completion notifications',
          importance: Importance.max,
          priority: Priority.max,
          autoCancel: true,
        );

        const iosDetails = DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBadge: false,
        );

        const details = NotificationDetails(
          android: androidDetails,
          iOS: iosDetails,
      macOS: iosDetails,
        );

        final id = DateTime.now().millisecondsSinceEpoch.remainder(1 << 31);
        await _plugin.show(
          id: id,
          title: 'Unable to open file',
          body: result.message,
          notificationDetails: details,
        );
      }
    } catch (e) {
      debugPrint('NotificationService: _openFile exception $e');
    }
  }
}
