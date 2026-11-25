import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:math' show Random, min;

import '../utils/api_endpoints.dart';
import 'api_service.dart';

/// The HRM notifications socket, listened to for one thing: the global
/// permission version.
///
/// The server sends `{"type": "permission_version", "version": n}` when a
/// socket connects and again whenever any role or grant changes. Everything
/// else on the socket (notifications) is ignored.
///
/// The credential in the URL is a one-minute, single-use ticket, never the
/// access token. A `ping` every [heartbeat] keeps proxies from closing an idle
/// socket, and a silent one is treated as dead. A dropped socket reconnects
/// with a growing delay for as long as [start] stands.
class PermissionVersionSocket {
  PermissionVersionSocket({
    required Future<String?> Function() fetchTicket,
    required Uri Function(String ticket) socketUri,
    Future<WebSocket> Function(Uri uri)? connect,
    this.heartbeat = const Duration(seconds: 25),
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
  factory PermissionVersionSocket.of(ApiService api) => PermissionVersionSocket(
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
  final List<Duration> retryDelays;

  /// A version arrived: the connection is working and this is the server's now.
  void Function(int version)? onVersion;

  /// The connection that delivered versions is gone; changes would be missed.
  void Function()? onDisconnected;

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
    onDisconnected?.call();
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
    } catch (error) {
      log('$error', name: 'PermissionVersionSocket');
      if (session == _session) _scheduleRetry();
    }
  }

  void _onData(int session, dynamic data) {
    if (session != _session) return;
    _silence.reset();
    if (data is! String) return;
    try {
      final message = jsonDecode(data);
      if (message is! Map || message['type'] != 'permission_version') return;
      final version = message['version'];
      if (version is num) onVersion?.call(version.toInt());
    } on FormatException {
      // Not ours to judge: only the version message matters here.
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
  }
}
