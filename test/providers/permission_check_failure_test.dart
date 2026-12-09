import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/permissions_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_server.dart';

final _checks = [
  PermissionCheckRequest('loan-management', 'view'),
  PermissionCheckRequest('loan-management', 'delete'),
];

void main() {
  late FakeServer server;
  late ApiService api;
  late PermissionsProvider provider;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'a',
      'refresh_token': 'r',
    });
    server = FakeServer();
    api = ApiService(authStorage: AuthStorage(), dio: server.dio());
    provider = PermissionsProvider(
      repository: PermissionsRepository(apiService: api),
    );
  });

  tearDown(() => api.dispose());

  void grant(bool Function(Map check) allowed) =>
      server.on('POST', ApiEndpoints.checkBulkPermissions, (r) {
        final checks = ((r.body as Map)['checks'] as List).cast<Map>();
        return FakeResponse(200, {
          'results': [
            for (final c in checks)
              {
                'feature': c['feature_name'],
                'action': c['action_name'],
                'has_permission': allowed(c),
              },
          ],
        });
      });

  /// Runs [act] with toasts on screen, and lets them expire.
  Future<T> withToasts<T>(WidgetTester tester, Future<T> Function() act) async {
    await tester.pumpWidget(
      const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
    );
    final result = await tester.runAsync(act);
    for (final ms in [0, 16, 300]) {
      await tester.pump(Duration(milliseconds: ms));
    }
    return result as T;
  }

  Future<void> drain(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'a refused check denies, says why, and is asked again next time',
    (tester) async {
      server.on(
        'POST',
        ApiEndpoints.checkBulkPermissions,
        (_) =>
            const FakeResponse(503, {'error': 'Permissions are being rebuilt'}),
      );

      final results = await withToasts(
        tester,
        () => provider.bulkCheckPermissions(requests: _checks, userId: 'u-1'),
      );

      expect(results.map((r) => (r.action, r.allowed, r.details.source)), [
        ('view', false, 'unavailable'),
        ('delete', false, 'unavailable'),
      ]);
      expect(provider.lastCheckError, 'Permissions are being rebuilt');
      expect(find.text('Permissions are being rebuilt'), findsOneWidget);
      await drain(tester);

      // Not cached: once the server answers, the real answer stands.
      grant((c) => c['action_name'] == 'view');
      final again = await tester.runAsync(
        () => provider.bulkCheckPermissions(requests: _checks, userId: 'u-1'),
      );
      expect(again!.map((r) => (r.action, r.allowed)), [
        ('view', true),
        ('delete', false),
      ]);
      expect(provider.lastCheckError, isNull);
      expect(server.requests, hasLength(2));
    },
  );

  testWidgets('an unreachable server is a network error, not a crash', (
    tester,
  ) async {
    server.handle((_) => throw StateError('connection refused'));
    final allowed = await withToasts(
      tester,
      () => provider.hasAllPermissions(
        feature: 'loan-management',
        actions: ['view'],
        userId: 'u-1',
      ),
    );
    expect(allowed, isFalse);
    expect(provider.lastCheckError, isNotNull);
    await drain(tester);
  });

  testWidgets('an answer without results is a failed check', (tester) async {
    server.on(
      'POST',
      ApiEndpoints.checkBulkPermissions,
      (_) => const FakeResponse(200, {'detail': 'ok'}),
    );
    final results = await withToasts(
      tester,
      () => provider.bulkCheckPermissions(requests: _checks, userId: 'u-1'),
    );
    expect(results.every((r) => !r.allowed), isTrue);
    expect(
      provider.lastCheckError,
      'The server did not answer the permission check',
    );
    await drain(tester);
  });

  testWidgets('a single check that fails denies', (tester) async {
    server.on(
      'POST',
      ApiEndpoints.checkSpecificPermission,
      (_) => const FakeResponse(403, {'detail': 'Not allowed to ask.'}),
    );
    final allowed = await withToasts(
      tester,
      () => provider.checkPermission(
        feature: 'loan-management',
        action: 'view',
        userId: 'u-1',
      ),
    );
    expect(allowed, isFalse);
    expect(provider.lastCheckError, 'Not allowed to ask.');
    await drain(tester);

    server.on(
      'POST',
      ApiEndpoints.checkSpecificPermission,
      (_) => const FakeResponse(200, {
        'feature': 'loan-management',
        'action': 'view',
        'has_permission': true,
      }),
    );
    final later = await tester.runAsync(
      () => provider.checkPermission(
        feature: 'loan-management',
        action: 'view',
        userId: 'u-1',
      ),
    );
    expect(later, isTrue);
    expect(provider.lastCheckError, isNull);
  });

  test(
    'the repository still reports a bad answer as an ApiException',
    () async {
      server.on(
        'POST',
        ApiEndpoints.checkBulkPermissions,
        (_) => const FakeResponse(200, [1, 2]),
      );
      await expectLater(
        PermissionsRepository(
          apiService: api,
        ).bulkCheckPermissions(requests: _checks, userId: 'u-1'),
        throwsA(isA<ApiException>()),
      );
    },
  );
}
