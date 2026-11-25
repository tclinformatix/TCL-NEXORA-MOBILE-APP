import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/services/permission_version_socket.dart';

/// A local stand-in for the HRM notifications socket.
class _Server {
  _Server._(this._http);

  final HttpServer _http;
  final List<WebSocket> sockets = [];
  final List<Uri> requests = [];
  final List<String> received = [];

  /// Whether pings are answered, and what is sent on connect.
  bool answers = true;
  int version = 7;

  static Future<_Server> start() async {
    final server = _Server._(await HttpServer.bind('127.0.0.1', 0));
    server._http.listen((request) async {
      server.requests.add(request.uri);
      final socket = await WebSocketTransformer.upgrade(request);
      server.sockets.add(socket);
      socket.listen((data) {
        server.received.add(data as String);
        if (server.answers) socket.add(jsonEncode({'type': 'pong'}));
      });
      // As the backend does: the notifications first, then the version.
      socket.add(jsonEncode({'type': 'initial', 'notifications': {}}));
      socket.add('not json');
      server.push(server.version, to: socket);
    });
    return server;
  }

  void push(int version, {WebSocket? to}) => (to ?? sockets.last).add(
    jsonEncode({'type': 'permission_version', 'version': version}),
  );

  Uri uri(String ticket) => Uri.parse(
    'ws://127.0.0.1:${_http.port}/ws/notifications/?ticket=$ticket',
  );

  Future<void> close() => _http.close(force: true);
}

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(done(), isTrue, reason: 'timed out waiting');
}

void main() {
  late _Server server;
  late List<int> versions;
  late int drops;
  late int tickets;

  setUp(() async {
    server = await _Server.start();
    versions = [];
    drops = 0;
    tickets = 0;
  });

  tearDown(() => server.close());

  PermissionVersionSocket socket({
    Duration heartbeat = const Duration(seconds: 25),
    Future<String?> Function()? ticket,
  }) {
    final socket =
        PermissionVersionSocket(
            fetchTicket: ticket ?? () async => 'ticket-${++tickets}',
            socketUri: server.uri,
            heartbeat: heartbeat,
            retryDelays: const [Duration(milliseconds: 20)],
          )
          ..onVersion = versions.add
          ..onDisconnected = () => drops++;
    addTearDown(socket.stop);
    return socket;
  }

  test('the socket address comes from the API address, with the ticket', () {
    expect(
      PermissionVersionSocket.socketUriFor(
        'http://10.0.2.2:8000/api',
        'a b',
      ).toString(),
      'ws://10.0.2.2:8000/ws/notifications/?ticket=a+b',
    );
    expect(
      PermissionVersionSocket.socketUriFor(
        'https://hrm.example.com/api',
        't',
      ).toString(),
      'wss://hrm.example.com/ws/notifications/?ticket=t',
    );
  });

  test('delivers the version on connect and on every change', () async {
    socket().start();

    await _until(() => versions.isNotEmpty);
    expect(versions, [7]);
    expect(server.requests.single.queryParameters, {'ticket': 'ticket-1'});

    server.push(8);
    await _until(() => versions.length == 2);
    expect(versions.last, 8);
  });

  test('pings to keep the connection open', () async {
    socket(heartbeat: const Duration(milliseconds: 40)).start();

    await _until(() => server.received.length >= 2);
    expect(jsonDecode(server.received.first), {'action': 'ping'});
    expect(drops, 0);
  });

  test('reconnects with a new ticket after the server hangs up', () async {
    socket().start();
    await _until(() => versions.isNotEmpty);

    server.version = 9;
    await server.sockets.single.close();

    await _until(() => versions.length == 2);
    expect(drops, 1);
    expect(versions.last, 9);
    expect(server.requests.last.queryParameters, {'ticket': 'ticket-2'});
  });

  test('a silent connection is dropped and replaced', () async {
    server.answers = false;
    socket(heartbeat: const Duration(milliseconds: 40)).start();

    await _until(() => server.sockets.length >= 2);
    expect(drops, greaterThanOrEqualTo(1));
  });

  test('without a ticket it keeps trying and never connects', () async {
    var asked = 0;
    socket(
      ticket: () async {
        asked++;
        return null;
      },
    ).start();

    await _until(() => asked >= 3);
    expect(server.requests, isEmpty);
    expect(versions, isEmpty);
  });

  test('stop closes the socket and nothing reconnects', () async {
    final subject = socket()..start();
    await _until(() => versions.isNotEmpty);

    subject.stop();
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(drops, 1);
    expect(server.requests, hasLength(1));
  });
}
