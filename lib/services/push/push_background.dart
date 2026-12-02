import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../notification_service.dart';
import 'push_payload.dart';

/// Runs in its own isolate when a push arrives while the app is in the
/// background or closed, so it must stand on its own and be a top-level
/// function.
///
/// The server sends a `notification` block, which the system puts in the tray
/// by itself (on the `default` channel the app creates at start); there is
/// nothing to do for those. A message carrying only `data` would never be seen,
/// so one that has a title is shown here.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (message.notification != null) return;
  final payload = PushPayload.fromData(message.data);
  if (payload.title.isEmpty) return;
  try {
    await Firebase.initializeApp();
    final notifications = NotificationService();
    await notifications.initialize();
    await notifications.showPush(payload);
  } on Object catch (error) {
    debugPrint('Background push not shown: $error');
  }
}
