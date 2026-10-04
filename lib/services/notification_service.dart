import 'dart:io';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:open_filex_plus/open_filex_plus.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin;

  static const MethodChannel _platformFilesChannel = MethodChannel('com.tclinformatix.nexora/files');

  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    const androidSettings = AndroidInitializationSettings('@drawable/ic_stat_notification');
    const iosSettings = DarwinInitializationSettings();

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) async {
        final payload = response.payload;
        if (payload == null || payload.isEmpty) return;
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
    );

    await _plugin.show(id: id, title: title, body: '$progress%', notificationDetails: details);
  }

  Future<void> showDownloadIndeterminate({
    required int id,
    required String title,
  }) async {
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

      final result = await OpenFilex.open(path, type: type);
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
