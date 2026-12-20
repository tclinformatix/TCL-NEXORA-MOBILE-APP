import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/user_model.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../helpers/fake_server.dart';

/// The fake server, with failures of the network itself in front of it.
class _UnsteadyServer extends FakeServer {
  /// Called first; a thrown error is what the network did.
  void Function(RequestOptions options)? network;
  final attempts = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    attempts.add(options);
    network?.call(options);
    return super.fetch(options, requestStream, cancelFuture);
  }
}

class _BrokenKeyStore extends Fake implements FlutterSecureStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<String?>.error(StateError('no keyring'));
}

DioException _offline(RequestOptions options) => DioException.connectionError(
  requestOptions: options,
  reason: 'unreachable',
);

void main() {
  late _UnsteadyServer server;
  late AuthStorage storage;
  late ApiService api;
  late int logouts;

  ApiService service(AuthStorage storage) {
    final dio = server.dio();
    dio.options
      ..sendTimeout = HttpTimeouts.send
      ..receiveTimeout = HttpTimeouts.receive;
    final api = ApiService(authStorage: storage, dio: dio);
    api.onForcedLogout.listen((_) => logouts++);
    addTearDown(api.dispose);
    return api;
  }

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    storage = AuthStorage();
    await storage.saveTokens(AuthTokens(access: 'a1', refresh: 'r1'));
    server = _UnsteadyServer();
    logouts = 0;
    api = service(storage);
  });

  group('an expired access token, when the refresh', () {
    setUp(
      () => server.on('GET', '/things/', (_) => const FakeResponse(401)),
    );

    Future<void> expectSession({required bool kept}) async {
      final res = await api.get('/things/');
      await pumpEventQueue();
      expect(res.statusCode, 401);
      expect(logouts, kept ? 0 : 1);
      expect(await storage.readRefreshToken(), kept ? 'r1' : isNull);
    }

    for (final status in [400, 401, 403]) {
      test('is refused with $status, ends the session', () async {
        server.on(
          'POST',
          ApiEndpoints.tokenRefresh,
          (_) => FakeResponse(status),
        );
        await expectSession(kept: false);
      });
    }

    for (final status in [429, 500, 503]) {
      test('is answered $status, keeps the session', () async {
        server.on(
          'POST',
          ApiEndpoints.tokenRefresh,
          (_) => FakeResponse(status),
        );
        await expectSession(kept: true);
      });
    }

    test('cannot reach the server, keeps the session', () async {
      server.network = (o) {
        if (o.path.endsWith(ApiEndpoints.tokenRefresh)) throw _offline(o);
      };
      await expectSession(kept: true);
    });

    test('times out, keeps the session', () async {
      server.network = (o) {
        if (o.path.endsWith(ApiEndpoints.tokenRefresh)) {
          throw DioException.receiveTimeout(
            timeout: HttpTimeouts.receive,
            requestOptions: o,
          );
        }
      };
      await expectSession(kept: true);
    });

    test('has no token to send, ends the session', () async {
      await storage.clearTokens();
      await expectSession(kept: false);
    });

    test('cannot read the key store, does not sign out', () async {
      api = service(AuthStorage(storage: _BrokenKeyStore()));
      final res = await api.get('/things/');
      await pumpEventQueue();
      expect(res.statusCode, 401);
      expect(logouts, 0);
    });
  });

  group('a lost connection', () {
    test('is tried once more for a GET', () async {
      server.on('GET', '/things/', (_) => const FakeResponse(200, {'n': 1}));
      server.network = (o) {
        if (server.attempts.length == 1) throw _offline(o);
      };
      final res = await api.get('/things/');
      expect(res.data, {'n': 1});
      expect(server.attempts, hasLength(2));
    });

    test('fails a GET after the second attempt', () async {
      server.network = (o) => throw _offline(o);
      await expectLater(
        api.get('/things/'),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.connectionError,
          ),
        ),
      );
      expect(server.attempts, hasLength(2));
    });

    test('is not tried again for a write', () async {
      server.network = (o) => throw _offline(o);
      await expectLater(
        api.post('/things/', data: {}, requiresAuth: true),
        throwsA(isA<DioException>()),
      );
      expect(server.attempts, hasLength(1));
    });

    test('an answer from the server is not tried again', () async {
      server.on('GET', '/things/', (_) => const FakeResponse(404));
      expect((await api.get('/things/')).statusCode, 404);
      expect(server.attempts, hasLength(1));
    });

    test('is not tried again once the request is cancelled', () async {
      final cancel = CancelToken();
      server.network = (o) {
        scheduleMicrotask(cancel.cancel);
        throw _offline(o);
      };
      await expectLater(
        api.get('/things/', cancelToken: cancel),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );
      expect(server.attempts, hasLength(1));
    });
  });

  group('the time allowed', () {
    setUp(() => server.handle((_) => const FakeResponse(200, {})));

    test('is short for a read and long for a write', () async {
      await api.get('/things/');
      await api.post('/things/', data: {}, requiresAuth: true);
      expect(server.attempts.map((o) => o.receiveTimeout), [
        HttpTimeouts.receive,
        HttpTimeouts.receiveSlow,
      ]);
      expect(server.attempts.last.sendTimeout, HttpTimeouts.send);
    });

    test('is long for a file the server builds', () async {
      final folder = await Directory.systemTemp.createTemp('nexora_http');
      addTearDown(() => folder.delete(recursive: true));
      await api.dio.download('/report/', '${folder.path}/report.pdf');
      expect(server.attempts.single.receiveTimeout, HttpTimeouts.receiveSlow);
    });

    test('is longest for files going up', () async {
      await api.dio.post<dynamic>(
        '/files/',
        data: FormData.fromMap({'name': 'a'}),
      );
      expect(server.attempts.single.sendTimeout, HttpTimeouts.sendFiles);
    });
  });
}
