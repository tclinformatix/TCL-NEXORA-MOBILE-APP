import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../platform_capabilities.dart';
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

/// The push network: where messages and the device's Firebase Installation ID
/// (FID) come from. A seam for tests; [FirebasePushTransport] is the real one.
abstract class PushTransport {
  /// Starts it. False when this build has no Firebase project behind it
  /// (`google-services.json` / `GoogleService-Info.plist` missing), in which
  /// case nothing else here is usable.
  Future<bool> start();

  /// This install's FID, the address the server pushes to, or null when there
  /// is none to be had yet.
  Future<String?> fid();

  /// Firebase registered this install, with its FID, again (a first
  /// registration, or one after the FID was reset).
  Stream<String> get registrations;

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
  String? _fid;
  final StreamController<String> _registrations =
      StreamController<String>.broadcast();

  @override
  Future<bool> start() async {
    if (_started) return true;
    if (!PlatformCapabilities.current.push) return false;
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
      // `onRegistered` is the only place the FID comes from. Listen before
      // asking, so an answer that is quick cannot be missed.
      FirebaseMessaging.instance.onRegistered.listen((fid) {
        _fid = fid;
        if (!_registrations.isClosed) _registrations.add(fid);
      });
      unawaited(_register());
      return _started = true;
    } on Object catch (error) {
      debugPrint('Push notifications are off: $error');
      return false;
    }
  }

  // The server pushes by Firebase Installation ID, which `register()` makes
  // Firebase hand out through `onRegistered`. The older `getToken()` /
  // `onTokenRefresh` are deprecated, and the server no longer accepts what they
  // return.
  Future<void> _register() async {
    try {
      await FirebaseMessaging.instance.register();
    } on Object catch (error) {
      // iOS has none until the APNs token arrives; Android none offline.
      debugPrint('Push registration is not ready: $error');
    }
  }

  @override
  Future<String?> fid() async {
    final known = _fid;
    if (known != null) return known;
    // Register again and wait for the answer; the caller sets the time it is
    // willing to wait.
    final next = _registrations.stream.first;
    await _register();
    return _fid ?? await next;
  }

  @override
  Stream<String> get registrations => _registrations.stream;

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
