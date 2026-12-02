import 'dart:async';

import 'package:flutter/foundation.dart';

import '../notification_service.dart';
import '../../routes/notification_link_router.dart';
import 'device_registration.dart';
import 'push_payload.dart';
import 'push_transport.dart';

/// Push notifications for the device: gets the token the server pushes to,
/// shows what arrives while the app is in front, and passes on what the user
/// taps.
///
/// Where each case is handled:
/// - **Closed or in the background:** the system itself puts the server's
///   `notification` block in the tray, on the `default` channel
///   ([NotificationService.pushChannelId]); a tap arrives here as
///   [PushTransport.launchMessage] or [PushTransport.openedMessages].
/// - **In front:** the system shows nothing, so [_foreground] posts the same
///   notification to the tray through [NotificationService.showPush]; a tap on
///   that arrives through [NotificationService.onPushTapped].
///
/// It belongs to the device, not to a session: it outlives sign-out.
class PushService implements DeviceRegistration {
  PushService({
    required PushTransport transport,
    required NotificationService notifications,
    DeviceIdentity? identity,
    void Function(PushPayload payload)? onOpen,
    this.tokenTimeout = const Duration(seconds: 5),
  }) : _transport = transport,
       _notifications = notifications,
       _identity = identity ?? DeviceIdentity(),
       _onOpen = onOpen ?? NotificationLinkRouter.open;

  /// The service of the running app, for the few places that have no context
  /// (the sign-out reset).
  static PushService? current;

  final PushTransport _transport;
  final NotificationService _notifications;
  final DeviceIdentity _identity;
  final void Function(PushPayload payload) _onOpen;

  /// How long signing in waits for a token before going without one.
  final Duration tokenTimeout;

  final StreamController<PushPayload> _received =
      StreamController<PushPayload>.broadcast();
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final Set<String> _seen = {};

  bool _available = false;
  String? _confirmedToken;

  /// Whether this build can receive pushes at all.
  bool get isAvailable => _available;

  /// Every notification that reaches the app while it is in front.
  Stream<PushPayload> get onReceived => _received.stream;

  /// A new token replaced the old one: the server has to hear of it.
  void Function()? onTokenChanged;

  Future<void> initialize() async {
    current = this;
    _notifications.onPushTapped = (payload) async => _opened(payload);
    _available = await _transport.start();
    if (!_available) return;

    _subscriptions
      ..add(_transport.foregroundMessages.listen(_foreground))
      ..add(
        _transport.openedMessages.listen(
          (message) => _opened(_payloadOf(message), id: message.id),
        ),
      )
      ..add(_transport.tokenRefreshes.listen((_) => onTokenChanged?.call()));

    // The notification that started the app, whichever way it was tapped.
    final launch = await _transport.launchMessage();
    if (launch != null) {
      _opened(_payloadOf(launch), id: launch.id);
    } else {
      final local = await _notifications.launchPush();
      if (local != null) _opened(local);
    }
  }

  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    await _received.close();
    if (current == this) current = null;
  }

  PushPayload _payloadOf(PushMessage message) => PushPayload.fromData(
    message.data,
    title: message.title,
    body: message.body,
  );

  Future<void> _foreground(PushMessage message) async {
    if (!_firstTime(message.id)) return;
    final payload = _payloadOf(message);
    // Nothing to show is not a message: a silent data push for the app alone.
    if (payload.title.isNotEmpty || payload.body.isNotEmpty) {
      await _notifications.showPush(payload);
    }
    if (!_received.isClosed) _received.add(payload);
  }

  void _opened(PushPayload payload, {String? id}) {
    if (!_firstTime(id == null ? null : 'open:$id')) return;
    _onOpen(payload);
  }

  /// FCM can hand the same message over twice (an open, then the launch
  /// message); each is acted on once.
  bool _firstTime(String? id) {
    if (id == null || id.isEmpty) return true;
    if (_seen.length > 200) _seen.clear();
    return _seen.add(id);
  }

  // ── Registration with the server ──────────────────────────────────────────

  Future<String?> token() async {
    if (!_available) return null;
    try {
      return await _transport.token().timeout(tokenTimeout);
    } on Object {
      return null;
    }
  }

  @override
  Future<Map<String, String>> payload() async {
    final token = await this.token();
    if (token == null || token.isEmpty) return const {};
    try {
      return {'fcm_token': token, ...await _identity.describe()};
    } on Object catch (error) {
      debugPrint('Device details unavailable: $error');
      return const {};
    }
  }

  @override
  void confirmed(Map<String, String> sent) {
    final token = sent['fcm_token'];
    if (token != null && token.isNotEmpty) _confirmedToken = token;
  }

  /// Whether the server has not yet been told this install's current token: it
  /// changed, or the app has not signed in or refreshed since it started.
  Future<bool> registrationStale() async {
    final token = await this.token();
    return token != null && token != _confirmedToken;
  }

  /// Takes every notification of this app out of the tray, and forgets the tap
  /// that was waiting: they belong to an account that is gone.
  Future<void> clearDelivered() async {
    NotificationLinkRouter.clearPending();
    await _notifications.cancelAll();
  }
}
