import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/services/notification_service.dart';
import 'package:nexora/services/push/device_registration.dart';
import 'package:nexora/services/push/push_payload.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/services/push/push_transport.dart';

class _FakeTransport implements PushTransport {
  bool configured = true;
  String? currentFid = 'fid-1';
  PushMessage? launch;
  bool slowFid = false;

  final foreground = StreamController<PushMessage>.broadcast();
  final opened = StreamController<PushMessage>.broadcast();
  final registered = StreamController<String>.broadcast();

  Future<void> close() async {
    await foreground.close();
    await opened.close();
    await registered.close();
  }

  @override
  Future<bool> start() async => configured;

  @override
  Future<String?> fid() async {
    if (slowFid) await Completer<void>().future;
    return currentFid;
  }

  @override
  Stream<String> get registrations => registered.stream;

  @override
  Stream<PushMessage> get foregroundMessages => foreground.stream;

  @override
  Stream<PushMessage> get openedMessages => opened.stream;

  @override
  Future<PushMessage?> launchMessage() async => launch;
}

class _FakeNotifications extends NotificationService {
  final shown = <PushPayload>[];
  PushPayload? launchedBy;
  int cancelled = 0;

  @override
  Future<void> showPush(PushPayload payload) async => shown.add(payload);

  @override
  Future<PushPayload?> launchPush() async => launchedBy;

  @override
  Future<void> cancelAll() async => cancelled++;
}

DeviceIdentity _identity() {
  String? stored;
  return DeviceIdentity(
    readId: () async => stored,
    writeId: (id) async => stored = id,
    name: () async => 'Pixel 9',
    version: () async => '1.0.0+3',
    platform: () => 'android',
  );
}

PushMessage _message({
  String id = 'm1',
  String title = 'Leave approved',
  String body = 'Your leave is approved.',
  String link = 'https://hrm.example.com/leave-management/my-leave-requests/7',
}) => PushMessage(
  id: id,
  title: title,
  body: body,
  data: {
    'notification_id': 'uuid-1',
    'user_notification_id': '42',
    'notification_type': 'success',
    'link': link,
  },
);

void main() {
  late _FakeTransport transport;
  late _FakeNotifications notifications;
  late List<PushPayload> opened;
  late PushService service;

  PushService build({Duration fidTimeout = const Duration(seconds: 5)}) =>
      PushService(
        transport: transport,
        notifications: notifications,
        identity: _identity(),
        onOpen: opened.add,
        fidTimeout: fidTimeout,
      );

  setUp(() {
    transport = _FakeTransport();
    notifications = _FakeNotifications();
    opened = [];
    service = build();
  });

  tearDown(() async {
    await service.dispose();
    await transport.close();
  });

  group('while it is still starting', () {
    test('what a token refresh carries waits for it', () async {
      final ready = Completer<void>();
      final starting = service.initialize(after: ready.future);
      var answered = false;
      final payload = service.payload().whenComplete(() => answered = true);
      await pumpEventQueue();
      expect(answered, isFalse);

      ready.complete();
      await starting;
      expect((await payload)['fid'], 'fid-1');
    });

    test('a start that hangs holds nobody up for long', () async {
      service = build(fidTimeout: const Duration(milliseconds: 20));
      unawaited(service.initialize(after: Completer<void>().future));
      expect(await service.fid(), isNull);
    });

    test('without a start there is nothing to wait for', () async {
      expect(await service.fid(), isNull);
    });
  });

  group('while the app is in front', () {
    test('a push is put in the tray and announced', () async {
      await service.initialize();
      final received = <PushPayload>[];
      service.onReceived.listen(received.add);

      transport.foreground.add(_message());
      await pumpEventQueue();

      expect(notifications.shown, hasLength(1));
      expect(notifications.shown.single.title, 'Leave approved');
      expect(notifications.shown.single.userNotificationId, 42);
      expect(received, hasLength(1));
    });

    test('the same message twice is shown once', () async {
      await service.initialize();
      transport.foreground
        ..add(_message())
        ..add(_message());
      await pumpEventQueue();
      expect(notifications.shown, hasLength(1));
    });

    test('a silent data push is announced but shows nothing', () async {
      await service.initialize();
      final received = <PushPayload>[];
      service.onReceived.listen(received.add);

      transport.foreground.add(
        const PushMessage(id: 's', data: {'user_notification_id': '9'}),
      );
      await pumpEventQueue();

      expect(notifications.shown, isEmpty);
      expect(received, hasLength(1));
    });

    test('a tap on the banner it showed opens the link', () async {
      await service.initialize();
      transport.foreground.add(_message());
      await pumpEventQueue();

      await notifications.onPushTapped!(notifications.shown.single);
      expect(opened.single.link, contains('my-leave-requests/7'));
    });
  });

  group('while the app is away', () {
    test('a tap on the one the system showed opens its link', () async {
      await service.initialize();
      transport.opened.add(_message(id: 'm9'));
      await pumpEventQueue();
      expect(opened.single.userNotificationId, 42);
      expect(opened.single.title, 'Leave approved');
    });

    test('the same tap delivered twice opens once', () async {
      await service.initialize();
      transport.opened
        ..add(_message(id: 'm9'))
        ..add(_message(id: 'm9'));
      await pumpEventQueue();
      expect(opened, hasLength(1));
    });

    test('the push that started the app is opened', () async {
      transport.launch = _message(id: 'launch');
      await service.initialize();
      expect(opened.single.link, contains('my-leave-requests/7'));
    });

    test('so is a banner of the app\'s own that started it', () async {
      notifications.launchedBy = const PushPayload(link: 'x/y/1', title: 'T');
      await service.initialize();
      expect(opened.single.link, 'x/y/1');
    });
  });

  group('without a Firebase project', () {
    test('it stays off and gives the server nothing', () async {
      transport.configured = false;
      await service.initialize();

      expect(service.isAvailable, isFalse);
      expect(await service.payload(), isEmpty);
      transport.foreground.add(_message());
      await pumpEventQueue();
      expect(notifications.shown, isEmpty);
    });
  });

  group('the device the server pushes to', () {
    test('is described by its FID and its install', () async {
      await service.initialize();
      final payload = await service.payload();
      expect(payload, {
        'fid': 'fid-1',
        'device_type': 'android',
        'device_id': payload['device_id'],
        'device_name': 'Pixel 9',
        'app_version': '1.0.0+3',
      });
      expect(payload['device_id'], isNotEmpty);
      // The same install every time, or the server would pile up rows.
      expect((await service.payload())['device_id'], payload['device_id']);
    });

    test('has nothing to say while there is no FID, and never hangs', () async {
      await service.initialize();
      transport.currentFid = null;
      expect(await service.payload(), isEmpty);

      transport.slowFid = true;
      service = build(fidTimeout: const Duration(milliseconds: 20));
      await service.initialize();
      expect(await service.payload(), isEmpty);
    });

    test('is told to the server until a call confirms it', () async {
      await service.initialize();
      expect(await service.registrationStale(), isTrue);

      service.confirmed(await service.payload());
      expect(await service.registrationStale(), isFalse);

      // A new FID makes it stale again.
      transport.currentFid = 'fid-2';
      expect(await service.registrationStale(), isTrue);
    });

    test('a new FID asks for it to be sent', () async {
      var asked = 0;
      await service.initialize();
      service.onFidChanged = () => asked++;
      transport.registered.add('fid-2');
      await pumpEventQueue();
      expect(asked, 1);
    });
  });

  test('signing out takes everything out of the tray', () async {
    await service.initialize();
    await service.clearDelivered();
    expect(notifications.cancelled, 1);
  });

  group('the payload', () {
    test('survives a trip through a local notification', () {
      final payload = PushPayload.decode(
        const PushPayload(
          notificationId: 'u',
          userNotificationId: 5,
          type: 'alert',
          link: 'a/b/1',
          title: 'T',
          body: 'B',
        ).encode(),
      )!;
      expect(payload.userNotificationId, 5);
      expect(payload.type, 'alert');
      expect(payload.link, 'a/b/1');
      expect(payload.body, 'B');
    });

    test('is not mistaken for a file the app downloaded', () {
      expect(
        PushPayload.decode('{"path":"/x.pdf","type":"application/pdf"}'),
        isNull,
      );
      expect(PushPayload.decode('/storage/x.pdf'), isNull);
      expect(PushPayload.decode(null), isNull);
    });

    test('names one system notification per message', () {
      const a = PushPayload(userNotificationId: 7);
      const b = PushPayload(userNotificationId: 7, title: 'again');
      expect(a.localId, b.localId);
      expect(a.localId, isNonNegative);
    });
  });
}
