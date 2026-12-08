import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/services/notification_service.dart';
import 'package:nexora/services/push/push_payload.dart';
import 'package:open_filex_plus/open_filex_plus.dart';

class _Plugin extends Fake implements FlutterLocalNotificationsPlugin {
  final shown = <({int id, String? title, String? body, String? payload})>[];
  final cancelled = <int>[];
  var cancelledAll = false;
  var broken = false;
  NotificationAppLaunchDetails? launch;
  DidReceiveNotificationResponseCallback? onTap;

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async {
    onTap = onDidReceiveNotificationResponse;
    return true;
  }

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async => shown.add((id: id, title: title, body: body, payload: payload));

  @override
  Future<void> cancel({required int id, String? tag}) async =>
      cancelled.add(id);

  @override
  Future<void> cancelAll() async {
    if (broken) throw PlatformException(code: 'broken');
    cancelledAll = true;
  }

  @override
  Future<NotificationAppLaunchDetails?>
  getNotificationAppLaunchDetails() async {
    if (broken) throw PlatformException(code: 'broken');
    return launch;
  }
}

NotificationResponse _tap(String? payload) => NotificationResponse(
  notificationResponseType: NotificationResponseType.selectedNotification,
  payload: payload,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const push = PushPayload(
    userNotificationId: 7,
    link: '/leave',
    title: 'Leave',
    body: 'Approved',
  );
  late _Plugin plugin;
  late NotificationService service;
  late List<(String, String?)> opened;
  late OpenResult openResult;

  setUp(() async {
    plugin = _Plugin();
    opened = [];
    openResult = OpenResult(type: ResultType.done, message: 'done');
    service = NotificationService(
      plugin: plugin,
      // Never the real one: it starts the machine's own file opener.
      openFile: (path, {type}) async {
        opened.add((path, type));
        return openResult;
      },
    );
    await service.initialize();
  });

  test('a tapped push comes back as it was shown', () async {
    PushPayload? tapped;
    service.onPushTapped = (p) async => tapped = p;
    await service.showPush(push);
    final shown = plugin.shown.single;
    expect((shown.id, shown.title, shown.body), (7, 'Leave', 'Approved'));

    plugin.onTap!(_tap(shown.payload));
    await pumpEventQueue();
    expect(tapped?.link, '/leave');
    expect(tapped?.userNotificationId, 7);
  });

  test('a tap without a payload does nothing', () async {
    var tapped = false;
    service.onPushTapped = (_) async => tapped = true;
    plugin.onTap!(_tap(null));
    plugin.onTap!(_tap(''));
    await pumpEventQueue();
    expect(tapped, isFalse);
    expect(plugin.shown, isEmpty);
  });

  test(
    'a finished download keeps its file; tapping it is not a push',
    () async {
      var tapped = false;
      service.onPushTapped = (_) async => tapped = true;
      await service.showDownloadCompleted(
        id: 3,
        title: 'report.pdf',
        body: 'Done',
        filePath: '/nowhere/report.pdf',
        mimeType: 'application/pdf',
      );
      final payload = plugin.shown.single.payload!;
      expect(jsonDecode(payload), {
        'path': '/nowhere/report.pdf',
        'type': 'application/pdf',
      });
      plugin.onTap!(_tap(payload));
      await pumpEventQueue();
      expect(tapped, isFalse);
      expect(opened, [('/nowhere/report.pdf', 'application/pdf')]);
      expect(plugin.shown, hasLength(1));
    },
  );

  test('a file that will not open says so', () async {
    openResult = OpenResult(type: ResultType.error, message: 'No app for it');
    plugin.onTap!(_tap('/nowhere/report.pdf'));
    await pumpEventQueue();
    expect(opened, [('/nowhere/report.pdf', 'application/pdf')]);
    expect(plugin.shown.single.title, 'Unable to open file');
    expect(plugin.shown.single.body, 'No app for it');
  });

  test('a failed download says why', () async {
    await service.showDownloadFailed(
      id: 4,
      title: 'report.pdf',
      body: 'No space left',
    );
    expect(plugin.shown.single.body, 'No space left');
  });

  test('the push that started the app', () async {
    expect(await service.launchPush(), isNull);
    plugin.launch = NotificationAppLaunchDetails(
      false,
      notificationResponse: _tap(push.encode()),
    );
    expect(await service.launchPush(), isNull);
    plugin.launch = NotificationAppLaunchDetails(
      true,
      notificationResponse: _tap(push.encode()),
    );
    expect((await service.launchPush())?.title, 'Leave');
  });

  test('cancelling', () async {
    await service.cancel(5);
    await service.cancelAll();
    expect(plugin.cancelled, [5]);
    expect(plugin.cancelledAll, isTrue);
  });

  test('a plugin that fails does not take the app with it', () async {
    plugin.broken = true;
    expect(await service.launchPush(), isNull);
    await service.cancelAll();
  });
}
