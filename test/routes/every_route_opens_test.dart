@Tags(['smoke'])
library;

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/bootstrap.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:toastification/toastification.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_server.dart';
import '../helpers/route_arguments.dart';
import '../helpers/sample_backend.dart';

/// How the fake server answers data requests; permission checks are granted
/// unless the mode says otherwise.
enum _Server {
  /// Permission checks are refused too, so every page shows what it shows
  /// someone without access.
  deniesAccess,

  /// Every data request is refused.
  refuses,

  /// Every request succeeds with an empty JSON object: no field the page
  /// expects is there.
  answersEmpty,

  /// The connection fails.
  unreachable,

  /// Every request the repository tests know gets their realistic answer.
  answersWithSampleData,
}

void main() {
  for (final mode in _Server.values) {
    testWidgets('every page opens and closes when the server ${mode.name}', (
      tester,
    ) async {
      // Signed in, as anyone reaching these pages is.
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
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final server = FakeServer()
        ..handle(
          (_) => switch (mode) {
            _Server.deniesAccess || _Server.refuses => const FakeResponse(403, {
              'detail': 'You do not have permission.',
            }),
            _Server.answersEmpty => const FakeResponse(
              200,
              <String, dynamic>{},
            ),
            _Server.unreachable => throw StateError('connection refused'),
            _Server.answersWithSampleData => null,
          },
        );
      if (mode == _Server.answersWithSampleData) serveSampleData(server);
      if (mode != _Server.deniesAccess) {
        // Every action is allowed, so pages go on to load their data.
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

      // The test font is far wider than the app's, so text that fits on a
      // phone overflows here; layout has its own screen tests. Any other error
      // still fails.
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed')) return;
        onError?.call(details);
      };
      addTearDown(() => FlutterError.onError = onError);

      final failures = <String, Set<String>>{};
      void collect(String route) {
        final e = tester.takeException();
        if (e != null) {
          (failures[route] ??= {}).add(e.toString().split('\n').first);
        }
      }

      final names =
          AppRoutes.routes.keys
              .where((n) => !notOpenedByName.contains(n))
              .toList()
            ..sort();
      for (final name in names) {
        final navigator = AppRoutes.navigatorKey.currentState!;
        navigator.pushNamed(name, arguments: argumentsFor(name));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          collect(name);
        }
        navigator.popUntil((r) => r.isFirst);
        await tester.pump(const Duration(seconds: 1));
        collect(name);
      }

      // Let every toast the pages raised expire.
      toastification.dismissAll();
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 2));

      expect(
        failures.entries
            .map((e) => '${e.key}: ${e.value.join(' | ')}')
            .toList(),
        isEmpty,
        reason: 'pages that threw while open',
      );
      expect(names.length, greaterThan(190));
      if (mode == _Server.answersWithSampleData) {
        expect(
          sampleHits.length,
          greaterThan(150),
          reason: 'pages got realistic answers',
        );
      }
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}
