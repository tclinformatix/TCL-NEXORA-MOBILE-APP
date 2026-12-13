import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/repositories/auth_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';
import 'package:nexora/models/user_model.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';

import '../../helpers/fake_server.dart';
import '../../helpers/repository_harness.dart';

/// A login answer as the server gives it: tokens, the user and the superuser flag.
const _signedIn = <String, dynamic>{
  'access': 'access-1',
  'refresh': 'refresh-1',
  'user': {
    'id': 'u-1',
    'employee_id': 'EMP-001',
    'company_id': 1,
    'username': 'EMP-001',
    'email': 'rafi@example.test',
    'is_staff': false,
    'is_active': true,
    'is_verified': true,
    'date_joined': '2026-11-30T10:00:00+06:00',
    'last_login': null,
    'is_employee': true,
  },
  'super_user': false,
};

void main() {
  late FakeServer server;
  late AuthStorage storage;
  late ApiService api;
  late AuthRepository repo;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    server = FakeServer();
    storage = AuthStorage();
    api = ApiService(authStorage: storage, dio: server.dio());
    repo = AuthRepository(apiService: api, authStorage: storage);
  });
  tearDown(() => api.dispose());

  group('signIn', () {
    test(
      'sends the credentials without a token and keeps the session',
      () async {
        server.on(
          'POST',
          ApiEndpoints.login,
          (_) => const FakeResponse(200, _signedIn),
        );

        final result = await repo.signIn(
          identifier: 'EMP-001',
          password: 'secret',
        );

        final request = server.requests.single;
        expect(request.body, {'identifier': 'EMP-001', 'password': 'secret'});
        expect(request.headers.containsKey('Authorization'), isFalse);
        expect(result.user.employeeId, 'EMP-001');
        expect(await storage.readAccessToken(), 'access-1');
        expect(await storage.readRefreshToken(), 'refresh-1');
        expect((await repo.getCachedUser())?.id, 'u-1');
        expect(await repo.hasAccessToken(), isTrue);
      },
    );

    test('a default password stops the sign-in and keeps nothing', () async {
      server.on(
        'POST',
        ApiEndpoints.login,
        (_) => const FakeResponse(200, {
          'password_change_required': true,
          'access': 'one-time',
        }),
      );

      await expectLater(
        repo.signIn(identifier: 'EMP-001', password: 'default'),
        throwsA(
          isA<PasswordChangeRequiredException>().having(
            (e) => e.token,
            'token',
            'one-time',
          ),
        ),
      );
      expect(await storage.readAccessToken(), isNull);
    });

    test('an unverified email remembers who must verify', () async {
      server.on(
        'POST',
        ApiEndpoints.login,
        (_) => const FakeResponse(403, {
          'error': 'Email not verified',
          'user_id': 'u-9',
        }),
      );

      await expectLater(
        repo.signIn(identifier: 'x', password: 'y'),
        throwsA(isA<ApiException>()),
      );
      expect(await repo.getPendingUserId(), 'u-9');
    });

    test('wrong credentials carry the server message', () async {
      server.on(
        'POST',
        ApiEndpoints.login,
        (_) => const FakeResponse(401, {'error': 'Invalid credentials'}),
      );

      await expectLater(
        repo.signIn(identifier: 'x', password: 'y'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.message, 'message', 'Invalid credentials'),
        ),
      );
    });
  });

  group('signOut', () {
    test(
      'ends the server session with the refresh token, then forgets it',
      () async {
        await storage.saveTokens(AuthTokens(access: 'a1', refresh: 'r1'));
        server.on(
          'POST',
          ApiEndpoints.logout,
          (_) => const FakeResponse(205, {}),
        );

        await repo.signOut();

        final request = server.requests.single;
        expect(request.headers['Authorization'], 'Bearer a1');
        expect(request.body, {'refresh': 'r1'});
        expect(await storage.readAccessToken(), isNull);
      },
    );

    test(
      'an expired token is refreshed once and the logout repeated',
      () async {
        await storage.saveTokens(AuthTokens(access: 'old', refresh: 'r1'));
        server.on(
          'POST',
          ApiEndpoints.logout,
          (r) => r.headers['Authorization'] == 'Bearer new'
              ? const FakeResponse(205, {})
              : const FakeResponse(401, {}),
        );
        server.on(
          'POST',
          ApiEndpoints.tokenRefresh,
          (_) => const FakeResponse(200, {'access': 'new', 'refresh': 'r2'}),
        );

        await repo.signOut();

        expect(
          server.requests.map(
            (r) => r.path.split('/').where((s) => s.isNotEmpty).last,
          ),
          ['logout', 'refresh', 'logout'],
        );
        expect(await storage.readAccessToken(), isNull);
      },
    );

    test('a server that cannot be reached still signs the user out', () async {
      await storage.saveTokens(AuthTokens(access: 'a1', refresh: 'r1'));
      server.handle((_) => throw StateError('offline'));

      await repo.signOut();

      expect(await storage.readAccessToken(), isNull);
    });
  });

  test(
    'a default password is changed with the one-time token, not a stored one',
    () async {
      await storage.saveTokens(AuthTokens(access: 'stale', refresh: 'r'));
      server.on(
        'POST',
        ApiEndpoints.changePassword,
        (_) => const FakeResponse(200, _signedIn),
      );

      await repo.changeDefaultPassword(
        token: 'one-time',
        currentPassword: 'a',
        newPassword: 'b',
        confirmNewPassword: 'b',
      );

      expect(
        server.requests.single.headers['Authorization'],
        'Bearer one-time',
      );
    },
  );

  group('the other account calls', () {
    testRepository<AuthRepository>(
      (api) => AuthRepository(apiService: api, authStorage: AuthStorage()),
      [
        ApiCase(
          'verifyEmail',
          (r) => r.verifyEmail(userId: 'u-1', verificationCode: '123456'),
          method: 'POST',
          path: ApiEndpoints.verifyEmail,
          body: {'user_id': 'u-1', 'verification_code': '123456'},
          ok: _signedIn,
        ),
        ApiCase(
          'resendVerification',
          (r) => r.resendVerification(userId: 'u-1'),
          method: 'POST',
          path: ApiEndpoints.resendVerification,
          body: {'user_id': 'u-1'},
        ),
        ApiCase(
          'signUp',
          (r) => r.signUp(
            employeeIdOrEmail: 'EMP-001',
            password: 'p',
            passwordConfirm: 'p',
          ),
          method: 'POST',
          path: ApiEndpoints.signup,
          body: {
            'employee_id_or_email': 'EMP-001',
            'password': 'p',
            'password_confirm': 'p',
          },
          okStatus: 201,
          ok: {'user_id': 'u-1'},
        ),
        ApiCase(
          'requestPasswordReset',
          (r) => r.requestPasswordReset(identifier: 'EMP-001'),
          method: 'POST',
          path: ApiEndpoints.passwordResetRequest,
          body: {'identifier': 'EMP-001'},
        ),
        ApiCase(
          'changeDefaultPassword',
          (r) => r.changeDefaultPassword(
            token: 'one-time',
            currentPassword: 'a',
            newPassword: 'b',
            confirmNewPassword: 'b',
          ),
          method: 'POST',
          path: ApiEndpoints.changePassword,
          body: {
            'current_password': 'a',
            'new_password': 'b',
            'confirm_new_password': 'b',
          },
          ok: _signedIn,
        ),
      ],
    );
  });
}
