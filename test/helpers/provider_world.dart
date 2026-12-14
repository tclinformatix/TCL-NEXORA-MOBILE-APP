import 'dart:async';
// The app's own providers and repositories, as main() wires them, talking to a
// fake server: one with the sample backend's answers, or one that fails.
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/bootstrap.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'app_harness.dart';
import 'fake_server.dart';
import 'sample_backend.dart';

enum Backend { sampleData, failing }

class ProviderWorld {
  final WidgetTester tester;
  final FakeServer server;
  ProviderWorld(this.tester, this.server);

  BuildContext get context => AppRoutes.navigatorKey.currentContext!;
  T read<T>() => Provider.of<T>(context, listen: false);

  /// Runs [action] to the end, with frames pumped while it waits.
  Future<R> run<R>(Future<R> Function() action) async {
    var done = false;
    late R result;
    Object? error;
    StackTrace? stack;
    unawaited(action().then(
      (v) {
        result = v;
        done = true;
      },
      onError: (Object e, StackTrace s) {
        error = e;
        stack = s;
        done = true;
      },
    ));
    for (var i = 0; i < 400 && !done; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    if (error != null) Error.throwWithStackTrace(error!, stack!);
    expect(done, isTrue, reason: 'the call finished');
    return result;
  }

  /// As [run], for calls that pass a server's refusal on to the page.
  Future<void> attempt(Future<Object?> Function() action) async {
    try {
      await run(action);
    } on ApiException {
      // Shown by the page that made the call.
    }
  }
}

/// Runs [body] once per backend state against the app's own providers.
void providerTest(
  String description,
  Future<void> Function(ProviderWorld world, Backend backend) body,
) {
  for (final backend in Backend.values) {
    testWidgets('$description (${backend.name})', (tester) async {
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
          'is_active': true,
          'is_verified': true,
          'super_user': false,
          'date_joined': '2024-01-01T00:00:00Z',
        }),
      });
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) return;
        onError?.call(d);
      };
      addTearDown(() => FlutterError.onError = onError);

      final server = FakeServer();
      switch (backend) {
        case Backend.sampleData:
          serveSampleData(server);
        case Backend.failing:
          server.handle(
            (_) => const FakeResponse(500, {'detail': 'Server error'}),
          );
      }
      server.on('POST', ApiEndpoints.checkBulkPermissions, (r) {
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
      });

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

      final before = server.requests.length;
      await body(ProviderWorld(tester, server), backend);
      expect(
        server.requests.length,
        greaterThan(before),
        reason: 'the calls reached the server',
      );

      toastification.dismissAll();
      await tester.pump(const Duration(seconds: 10));
      // A page may still show a spinner; only its timers must have run out.
      await tester.pump(const Duration(seconds: 2));
    });
  }
}
