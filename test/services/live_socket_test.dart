import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/services/live_socket.dart';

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

  /// What a `fetch-notifications` is answered with; null leaves it unanswered.
  Map<String, dynamic>? Function(Map<String, dynamic> request)? fetches;

  static Future<_Server> start() async {
    final server = _Server._(await HttpServer.bind('127.0.0.1', 0));
    server._http.listen((request) async {
      server.requests.add(request.uri);
      final socket = await WebSocketTransformer.upgrade(request);
      server.sockets.add(socket);
      socket.listen((data) {
        server.received.add(data as String);
        final message = jsonDecode(data) as Map<String, dynamic>;
        if (message['action'] == 'fetch-notifications') {
          final reply = server.fetches?.call(message);
          if (reply != null) {
            socket.add(jsonEncode({'type': 'notifications', ...reply}));
          }
        } else if (server.answers) {
          socket.add(jsonEncode({'type': 'pong'}));
        }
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

  LiveSocket socket({
    Duration heartbeat = const Duration(seconds: 25),
    Duration requestTimeout = const Duration(seconds: 2),
    Future<String?> Function()? ticket,
  }) {
    final socket =
        LiveSocket(
            fetchTicket: ticket ?? () async => 'ticket-${++tickets}',
            socketUri: server.uri,
            heartbeat: heartbeat,
            requestTimeout: requestTimeout,
            retryDelays: const [Duration(milliseconds: 20)],
          )
          ..onVersion = versions.add
          ..onDisconnected = () => drops++;
    addTearDown(socket.stop);
    return socket;
  }

  test('the socket address comes from the API address, with the ticket', () {
    expect(
      LiveSocket.socketUriFor(
        'http://10.0.2.2:8000/api',
        'a b',
      ).toString(),
      'ws://10.0.2.2:8000/ws/notifications/?ticket=a+b',
    );
    expect(
      LiveSocket.socketUriFor(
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

  group('notifications', () {
    const fetch = 'fetch-notifications';

    test('their messages reach the stream; pongs and versions do not', () async {
      final subject = socket();
      final heard = <String>[];
      subject.messages.listen((message) => heard.add('${message['type']}'));
      subject.start();
      await _until(() => versions.isNotEmpty);

      server.push(8);
      server.sockets.single.add(
        jsonEncode({
          'type': 'new_notification',
          'notification': {'id': 5},
        }),
      );
      await _until(() => heard.length == 2);

      expect(heard, ['initial', 'new_notification']);
      expect(versions, [7, 8]);
      expect(subject.isOpen, isTrue);
    });

    test('a request waits for the connection and gets its reply', () async {
      server.fetches = (request) => {
        'notifications': {'count': 4, 'page_echo': request['page']},
      };
      // Asked at once, before the socket has opened.
      final reply = await (socket()..start()).request({
        'action': fetch,
        'page': 3,
      });

      expect(reply['notifications'], {'count': 4, 'page_echo': 3});
      expect(
        jsonDecode(server.received.where((m) => m.contains(fetch)).single),
        {'action': fetch, 'page': 3},
      );
    });

    test('replies are matched to requests in the order asked', () async {
      server.fetches = (request) => {'page_echo': request['page']};
      final subject = socket()..start();

      final replies = await Future.wait([
        subject.request({'action': fetch, 'page': 1}),
        subject.request({'action': fetch, 'page': 2}),
        subject.request({'action': fetch, 'page': 3}),
      ]);

      expect([for (final r in replies) r['page_echo']], [1, 2, 3]);
    });

    test('a request fails at once while the socket is off', () async {
      expect(
        socket().request({'action': fetch}),
        throwsA(isA<LiveSocketException>()),
      );
    });

    test('an unanswered request ends the connection, and the next works', () async {
      server.fetches = (_) => null;
      final subject = socket(requestTimeout: const Duration(milliseconds: 150))
        ..start();
      await _until(() => subject.isOpen);

      await expectLater(
        subject.request({'action': fetch}),
        throwsA(isA<LiveSocketException>()),
      );
      // A late answer could not be told from the next one's, so it started over.
      await _until(() => server.sockets.length == 2);
      expect(drops, 1);

      server.fetches = (_) => {'ok': true};
      final reply = await subject.request({'action': fetch});
      expect(reply['ok'], isTrue);
    });

    test('a connection lost meanwhile fails the request', () async {
      server.fetches = (_) {
        server.sockets.last.close();
        return null;
      };
      final subject = socket()..start();

      await expectLater(
        subject.request({'action': fetch}),
        throwsA(isA<LiveSocketException>()),
      );
    });
  });
}
