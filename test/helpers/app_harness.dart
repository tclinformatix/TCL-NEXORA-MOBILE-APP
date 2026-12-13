import 'dart:async';

import 'package:nexora/services/notification_service.dart';
import 'package:nexora/services/push/push_payload.dart';
import 'package:nexora/services/push/push_transport.dart';

/// Push with no Firebase project behind it: the app treats push as off.
class OffPushTransport implements PushTransport {
  @override
  Future<bool> start() async => false;

  @override
  Future<String?> fid() async => null;

  @override
  Stream<String> get registrations => const Stream.empty();

  @override
  Stream<PushMessage> get foregroundMessages => const Stream.empty();

  @override
  Stream<PushMessage> get openedMessages => const Stream.empty();

  @override
  Future<PushMessage?> launchMessage() async => null;
}

/// Local notifications that never reach the platform plugin.
class QuietNotificationService extends NotificationService {
  @override
  Future<void> showPush(PushPayload payload) async {}

  @override
  Future<PushPayload?> launchPush() async => null;

  @override
  Future<void> cancelAll() async {}
}
