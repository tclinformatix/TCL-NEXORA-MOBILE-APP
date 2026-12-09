import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/user_model.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../helpers/fake_server.dart';

void main() {
  late FakeServer server;
  late AuthStorage storage;
  late ApiService api;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    storage = AuthStorage();
    await storage.saveTokens(AuthTokens(access: 'old-access', refresh: 'r1'));
    server = FakeServer();
    api = ApiService(authStorage: storage, dio: server.dio());
  });

  tearDown(() => api.dispose());

  test('requests go to the injected Dio, with the access token', () async {
    server.on('GET', '/things/', (_) => const FakeResponse(200, {'ok': true}));

    final res = await api.get('/things/');

    expect(res.statusCode, 200);
    expect(res.data, {'ok': true});
    expect(
      server.requests.single.headers['Authorization'],
      'Bearer old-access',
    );
  });

  test(
    'a 401 refreshes the token through the same server and retries',
    () async {
      server.on(
        'GET',
        '/things/',
        (r) => r.headers['Authorization'] == 'Bearer new-access'
            ? const FakeResponse(200, {'ok': true})
            : const FakeResponse(401, {'detail': 'expired'}),
      );
      server.on('POST', ApiEndpoints.tokenRefresh, (r) {
        expect((r.body as Map)['refresh'], 'r1');
        return const FakeResponse(200, {
          'access': 'new-access',
          'refresh': 'r2',
        });
      });

      final res = await api.get('/things/');

      expect(res.statusCode, 200);
      expect(server.requests.map((r) => r.method), ['GET', 'POST', 'GET']);
      expect(await storage.readAccessToken(), 'new-access');
      expect(await storage.readRefreshToken(), 'r2');
    },
  );

  test('a refused refresh signs the user out', () async {
    server.on('GET', '/things/', (_) => const FakeResponse(401));
    server.on(
      'POST',
      ApiEndpoints.tokenRefresh,
      (_) => const FakeResponse(401),
    );
    final loggedOut = api.onForcedLogout.first;

    final res = await api.get('/things/');

    expect(res.statusCode, 401);
    await loggedOut;
    expect(await storage.readAccessToken(), isNull);
  });

  test('a request that does not need auth carries no token', () async {
    server.on('POST', '/open/', (_) => const FakeResponse(200, {}));

    await api.post('/open/', data: {'a': 1});

    expect(
      server.requests.single.headers.containsKey('Authorization'),
      isFalse,
    );
    expect(server.requests.single.body, {'a': 1});
  });
}
