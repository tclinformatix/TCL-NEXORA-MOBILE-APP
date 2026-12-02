import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'push_background.dart';

/// A push message, reduced to what the app reads.
class PushMessage {
  final String? id;
  final Map<String, dynamic> data;
  final String? title;
  final String? body;

  const PushMessage({this.id, this.data = const {}, this.title, this.body});

  factory PushMessage.fromRemote(RemoteMessage message) => PushMessage(
    id: message.messageId,
    data: message.data,
    title: message.notification?.title,
    body: message.notification?.body,
  );
}

/// The push network: where messages and the device's token come from. A seam
/// for tests; [FirebasePushTransport] is the real one.
abstract class PushTransport {
  /// Starts it. False when this build has no Firebase project behind it
  /// (`google-services.json` / `GoogleService-Info.plist` missing), in which
  /// case nothing else here is usable.
  Future<bool> start();

  /// This install's token, or null when there is none to be had.
  Future<String?> token();

  /// A new token replaced the old one.
  Stream<String> get tokenRefreshes;

  /// A message that arrived while the app is in front.
  Stream<PushMessage> get foregroundMessages;

  /// The user tapped a notification the system showed while the app was in the
  /// background.
  Stream<PushMessage> get openedMessages;

  /// The notification the user tapped to start the app from closed, once.
  Future<PushMessage?> launchMessage();
}

class FirebasePushTransport implements PushTransport {
  bool _started = false;

  @override
  Future<bool> start() async {
    if (_started) return true;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      // The app puts its own banner up for a message that arrives in front (on
      // every platform alike), so the system must not add a second one.
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
            alert: false,
            badge: false,
            sound: false,
          );
      return _started = true;
    } on Object catch (error) {
      debugPrint('Push notifications are off: $error');
      return false;
    }
  }

  // The server pushes to classic FCM registration tokens (Admin SDK
  // `send_each_for_multicast`). The newer `register()` / `onRegistered` hand out
  // a Firebase Installation ID for direct send, which is not what it stores, so
  // the older calls are the right ones here.
  @override
  Future<String?> token() async {
    try {
      // ignore: deprecated_member_use
      return await FirebaseMessaging.instance.getToken();
    } on Object catch (error) {
      // iOS has none until the APNs token arrives; Android none offline.
      debugPrint('No push token yet: $error');
      return null;
    }
  }

  @override
  Stream<String> get tokenRefreshes =>
      // ignore: deprecated_member_use
      FirebaseMessaging.instance.onTokenRefresh;

  @override
  Stream<PushMessage> get foregroundMessages =>
      FirebaseMessaging.onMessage.map(PushMessage.fromRemote);

  @override
  Stream<PushMessage> get openedMessages =>
      FirebaseMessaging.onMessageOpenedApp.map(PushMessage.fromRemote);

  @override
  Future<PushMessage?> launchMessage() async {
    try {
      final message = await FirebaseMessaging.instance.getInitialMessage();
      return message == null ? null : PushMessage.fromRemote(message);
    } on Object {
      return null;
    }
  }
}
