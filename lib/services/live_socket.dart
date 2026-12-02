import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:math' show Random, min;

import '../utils/api_endpoints.dart';
import 'api_service.dart';

/// The live connection could not do what was asked: it is off, never opened,
/// closed meanwhile, or the server did not answer.
class LiveSocketException implements Exception {
  final String message;

  const LiveSocketException(this.message);

  @override
  String toString() => message;
}

/// The HRM server's live socket (`/ws/notifications/`), one per signed-in
/// session. The same connection carries two things:
///
/// - **The permission version.** `{"type": "permission_version", "version": n}`
///   when the socket connects and again whenever any role or grant changes,
///   handed to [onVersion].
/// - **Notifications.** `initial` (the newest ones and the unread count, sent on
///   every connect) and `new_notification` (one that was just sent to this user)
///   arrive on [messages]. [request] asks it a question (`fetch-notifications`,
///   the only way to filter by date) and returns the reply.
///
/// The credential in the URL is a one-minute, single-use ticket, never the
/// access token. A `ping` every [heartbeat] keeps proxies from closing an idle
/// socket, and a silent one is treated as dead. A dropped socket reconnects
/// with a growing delay for as long as [start] stands.
class LiveSocket {
  LiveSocket({
    required Future<String?> Function() fetchTicket,
    required Uri Function(String ticket) socketUri,
    Future<WebSocket> Function(Uri uri)? connect,
    this.heartbeat = const Duration(seconds: 25),
    this.requestTimeout = const Duration(seconds: 12),
    this.retryDelays = const [
      Duration(seconds: 2),
      Duration(seconds: 5),
      Duration(seconds: 10),
      Duration(seconds: 30),
      Duration(seconds: 60),
    ],
    Random? random,
  }) : _fetchTicket = fetchTicket,
       _socketUri = socketUri,
       _connectSocket = connect ?? ((uri) => WebSocket.connect('$uri')),
       _random = random ?? Random();

  /// The socket of the HRM backend, signed in through [api].
  factory LiveSocket.of(ApiService api) => LiveSocket(
    fetchTicket: () async {
      // Through ApiService, so an expired access token is refreshed first.
      final response = await api.post(
        ApiEndpoints.websocketTicket,
        requiresAuth: true,
        backend: BackendSource.hrm,
      );
      final data = response.data;
      if (response.statusCode != 200 || data is! Map) return null;
      return data['ticket']?.toString();
    },
    socketUri: (ticket) =>
        socketUriFor(BackendConfig.apiBaseUrl(BackendSource.hrm), ticket),
  );

  /// `http://host:8000/api` → `ws://host:8000/ws/notifications/?ticket=…`.
  static Uri socketUriFor(String apiBaseUrl, String ticket) {
    final api = Uri.parse(apiBaseUrl);
    return Uri(
      scheme: api.scheme == 'https' ? 'wss' : 'ws',
      host: api.host,
      port: api.hasPort ? api.port : null,
      path: '/ws/notifications/',
      queryParameters: {'ticket': ticket},
    );
  }

  static const Duration _connectTimeout = Duration(seconds: 15);

  /// How long a connection must have lasted before the delays start over.
  static const Duration _stableAfter = Duration(seconds: 60);

  final Future<String?> Function() _fetchTicket;
  final Uri Function(String ticket) _socketUri;
  final Future<WebSocket> Function(Uri uri) _connectSocket;
  final Random _random;
  final Duration heartbeat;

  /// How long [request] waits for a connection, and then for the answer.
  final Duration requestTimeout;
  final List<Duration> retryDelays;

  /// A version arrived: the connection is working and this is the server's now.
  void Function(int version)? onVersion;

  /// The connection that delivered versions is gone; changes would be missed.
  void Function()? onDisconnected;

  final StreamController<Map<String, dynamic>> _messages =
      StreamController<Map<String, dynamic>>.broadcast();

  /// Requests sent and not yet answered, oldest first: the server answers in
  /// the order it was asked.
  final List<_Pending> _pending = [];
  final List<Completer<void>> _openWaiters = [];

  bool _wanted = false;

  /// Bumped on every connect and close, so late callbacks are ignored.
  int _session = 0;
  int _attempts = 0;
  WebSocket? _socket;
  StreamSubscription<dynamic>? _subscription;
  Timer? _retryTimer;
  Timer? _heartbeatTimer;
  final Stopwatch _silence = Stopwatch();
  final Stopwatch _age = Stopwatch();

  bool get isStarted => _wanted;

  /// Whether a connection is open right now.
  bool get isOpen => _socket != null;

  /// What the server sends besides pongs and the permission version
  /// (`initial`, `new_notification`, …), as it arrives.
  Stream<Map<String, dynamic>> get messages => _messages.stream;

  void start() {
    if (_wanted) return;
    _wanted = true;
    _attempts = 0;
    unawaited(_connect());
  }

  void stop() {
    if (!_wanted) return;
    _wanted = false;
    _close();
    _failWaiters('Live updates are off.');
    onDisconnected?.call();
  }

  /// Ends it for good: the owner is going away.
  void dispose() {
    stop();
    unawaited(_messages.close());
  }

  /// Sends [payload] and returns the server's next message of type [reply].
  ///
  /// Waits for the connection to open (it may be on its way back after a drop).
  /// The server has no request ids, so the answers are matched in order, and an
  /// answer that never comes ends the connection: a late one would be taken for
  /// the next request's.
  Future<Map<String, dynamic>> request(
    Map<String, dynamic> payload, {
    String reply = 'notifications',
  }) async {
    if (!_wanted) throw const LiveSocketException('Live updates are off.');
    await _untilOpen();
    final socket = _socket;
    if (socket == null) {
      throw const LiveSocketException('The live connection is not open.');
    }
    final pending = _Pending(reply);
    _pending.add(pending);
    socket.add(jsonEncode(payload));
    try {
      return await pending.completer.future.timeout(requestTimeout);
    } on TimeoutException {
      _pending.remove(pending);
      _drop(_session);
      throw const LiveSocketException('The server did not answer in time.');
    }
  }

  Future<void> _untilOpen() async {
    if (_socket != null) return;
    final waiter = Completer<void>();
    _openWaiters.add(waiter);
    try {
      await waiter.future.timeout(requestTimeout);
    } on TimeoutException {
      _openWaiters.remove(waiter);
      throw const LiveSocketException('It did not open in time.');
    }
  }

  void _failWaiters(String why) {
    final waiters = List.of(_openWaiters);
    _openWaiters.clear();
    for (final waiter in waiters) {
      waiter.completeError(LiveSocketException(why));
    }
  }

  void _failPending(String why) {
    final pending = List.of(_pending);
    _pending.clear();
    for (final request in pending) {
      request.completer.completeError(LiveSocketException(why));
    }
  }

  Future<void> _connect() async {
    final session = ++_session;
    try {
      final ticket = await _fetchTicket();
      if (session != _session) return;
      if (ticket == null || ticket.isEmpty) return _scheduleRetry();

      final socket = await _connectSocket(
        _socketUri(ticket),
      ).timeout(_connectTimeout);
      if (session != _session) {
        unawaited(socket.close());
        return;
      }

      _socket = socket;
      _silence
        ..reset()
        ..start();
      _age
        ..reset()
        ..start();
      _subscription = socket.listen(
        (data) => _onData(session, data),
        onError: (Object _) => _drop(session),
        onDone: () => _drop(session),
        cancelOnError: true,
      );
      _heartbeatTimer = Timer.periodic(heartbeat, (_) => _beat(session));
      final waiters = List.of(_openWaiters);
      _openWaiters.clear();
      for (final waiter in waiters) {
        waiter.complete();
      }
    } catch (error) {
      log('$error', name: 'LiveSocket');
      if (session == _session) _scheduleRetry();
    }
  }

  void _onData(int session, dynamic data) {
    if (session != _session) return;
    _silence.reset();
    if (data is! String) return;
    try {
      final message = jsonDecode(data);
      if (message is! Map) return;
      final type = message['type'];
      if (type == 'pong') return;
      if (type == 'permission_version') {
        final version = message['version'];
        if (version is num) onVersion?.call(version.toInt());
        return;
      }
      final map = message.cast<String, dynamic>();
      final at = _pending.indexWhere((request) => request.reply == type);
      if (at >= 0) {
        _pending.removeAt(at).completer.complete(map);
      } else if (!_messages.isClosed) {
        _messages.add(map);
      }
    } on FormatException {
      // Not ours to judge: only the messages above matter here.
    }
  }

  void _beat(int session) {
    if (session != _session) return;
    // Two pings went unanswered: the network changed under the socket.
    if (_silence.elapsed > heartbeat * 2.5) return _drop(session);
    _socket?.add(jsonEncode({'action': 'ping'}));
  }

  void _drop(int session) {
    if (session != _session) return;
    if (_age.elapsed >= _stableAfter) _attempts = 0;
    _close();
    onDisconnected?.call();
    _scheduleRetry();
  }

  void _scheduleRetry() {
    if (!_wanted) return;
    final base = retryDelays[min(_attempts, retryDelays.length - 1)];
    _attempts++;
    // Jitter, so the phones in one office don't all reconnect together.
    _retryTimer?.cancel();
    _retryTimer = Timer(base * (0.8 + _random.nextDouble() * 0.4), () {
      if (_wanted) unawaited(_connect());
    });
  }

  void _close() {
    _session++;
    _retryTimer?.cancel();
    _heartbeatTimer?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
    unawaited(_socket?.close().catchError((Object _) {}));
    _socket = null;
    _failPending('The live connection closed.');
  }
}

class _Pending {
  final String reply;
  final Completer<Map<String, dynamic>> completer =
      Completer<Map<String, dynamic>>();

  _Pending(this.reply);
}
