// The whole app, signed in, against a fake server: what the tests that open
// every page start from.
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/app/bootstrap.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/api_endpoints.dart';

import 'app_harness.dart';
import 'fake_server.dart';

/// Stores a signed-in session, as anyone reaching the inner pages has.
void signIn() {
  FlutterSecureStorage.setMockInitialValues({
    'access_token': 'access',
    'refresh_token': 'refresh',
    'user_data': jsonEncode({
      'id': 'u-1',
      'employee_id': 'e-1',
      'company_id': 1,
      'username': 'rahim',
      'email': 'rahim@example.com',
      'is_staff': true,
      'is_employee': true,
      'is_active': true,
      'is_verified': true,
      'super_user': false,
      'date_joined': '2024-01-01T00:00:00Z',
      'last_login': '2026-12-01T00:00:00Z',
    }),
  });
}

/// Every permission check on [server] says yes, so pages go on to load data.
void grantEverything(FakeServer server) {
  server
    ..on('POST', ApiEndpoints.checkBulkPermissions, (r) {
      final checks = ((r.body as Map)['checks'] as List).cast<Map>();
      return FakeResponse(200, {
        'results': [
          for (final c in checks)
            {
              'feature': c['feature_name'],
              'action': c['action_name'],
              'has_permission': true,
            },
        ],
      });
    })
    ..on('POST', ApiEndpoints.checkSpecificPermission, (r) {
      final body = r.body as Map;
      return FakeResponse(200, {
        'feature': body['feature_name'],
        'action': body['action_name'],
        'has_permission': true,
      });
    });
}

/// Starts the app against [server] and lets it reach its first page.
Future<void> pumpSignedInApp(WidgetTester tester, FakeServer server) async {
  final notifications = QuietNotificationService();
  await tester.pumpWidget(
    buildApp(
      themeProvider: ThemeProvider(),
      notificationService: notifications,
      pushService: PushService(
        transport: OffPushTransport(),
        notifications: notifications,
      ),
      dio: server.dio(),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}
