// The app's main journeys, end to end: the real app with every provider, its
// screens and navigation, against a fake server. The same flows run on the
// host (test/flows/app_flows_test.dart, every push) and on a device or
// emulator (integration_test/app_flows_test.dart).
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/bootstrap.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:nexora/screens/dashboards/dashboard_analytics_screen.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../../test/helpers/app_harness.dart';
import '../../test/helpers/fake_server.dart';

const _user = {
  'id': 'u-1',
  'employee_id': 'TCL-0001',
  'company_id': 1,
  'username': 'rahim',
  'email': 'rahim@example.com',
  'is_staff': true,
  'is_employee': true,
  'is_active': true,
  'is_verified': true,
  'date_joined': '2024-01-01T00:00:00Z',
  'last_login': '2026-12-01T00:00:00Z',
};

/// A server that knows one user, grants every permission and has no data.
FakeServer _server() {
  final server = FakeServer()
    ..handle((_) => const FakeResponse(200, <String, dynamic>{}));
  server
    ..on('POST', ApiEndpoints.login, (r) {
      final body = r.body as Map;
      if (body['identifier'] == 'rahim' &&
          body['password'] == 'correct horse') {
        return const FakeResponse(200, {
          'access': 'access-1',
          'refresh': 'refresh-1',
          'user': _user,
          'super_user': false,
        });
      }
      return const FakeResponse(401, {'error': 'Invalid credentials'});
    })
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
    ..on('POST', ApiEndpoints.logout, (_) => const FakeResponse(205));
  return server;
}

/// Boots the real app against [server] (by default one user, every
/// permission, no data); [configure] adds a journey's own endpoints.
Future<FakeServer> startApp(
  WidgetTester tester, {
  bool signedIn = false,
  FakeServer? server,
  void Function(FakeServer server)? configure,
}) async {
  FlutterSecureStorage.setMockInitialValues({
    if (signedIn) ...{
      'access_token': 'access-0',
      'refresh_token': 'refresh-0',
      'user_data': jsonEncode({..._user, 'super_user': false}),
    },
  });
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  // The test font is far wider than the app's, so on the host text that fits
  // on a phone overflows; layout has its own tests. Other errors still fail.
  final onError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    onError?.call(details);
  };
  addTearDown(() => FlutterError.onError = onError);

  final s = server ?? _server();
  configure?.call(s);
  final notifications = QuietNotificationService();
  await tester.pumpWidget(
    buildApp(
      themeProvider: ThemeProvider(),
      notificationService: notifications,
      pushService: PushService(
        transport: OffPushTransport(),
        notifications: notifications,
      ),
      dio: s.dio(),
    ),
  );
  // The splash holds for a second, then hands over.
  await tester.pump(const Duration(seconds: 1));
  await settle(tester);
  return s;
}

/// Settles, with time for page transitions and the dashboard's loads.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> clearToasts(WidgetTester tester) async {
  toastification.dismissAll();
  await tester.pump(const Duration(seconds: 2));
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

Future<void> _signIn(WidgetTester tester, String id, String password) async {
  await tester.enterText(_field('Employee ID or Email'), id);
  await tester.enterText(_field('Password'), password);
  await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In').first);
  await settle(tester);
}

/// Opens the drawer's account menu and logs out.
Future<void> _logOut(WidgetTester tester) async {
  final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold).first);
  scaffold.openDrawer();
  await settle(tester);
  // The account tile; the profile is empty on this server.
  await tester.tap(find.text('Employee ID unavailable').last);
  await settle(tester);
  await tester.tap(find.text('Logout').last);
  await settle(tester);
  // The confirmation dialog.
  await tester.tap(
    find
        .descendant(of: find.byType(Dialog), matching: find.text('Logout'))
        .last,
  );
  await settle(tester);
}

void appFlows() {
  group('signing in', () {
    testWidgets('a wrong password says why and stays on the sign-in page', (
      tester,
    ) async {
      await startApp(tester);
      expect(find.byType(LoginScreen), findsOneWidget);

      await _signIn(tester, 'rahim', 'wrong');
      // On a phone the message is a native toast, outside the widget tree.
      final auth = tester
          .element(find.byType(LoginScreen))
          .read<AuthProvider>();
      expect(auth.errorMessage, 'Invalid credentials');
      expect(find.byType(LoginScreen), findsOneWidget);
      await clearToasts(tester);
    });

    testWidgets(
      'the right password opens the dashboard and keeps the session',
      (tester) async {
        final server = await startApp(tester);
        await _signIn(tester, 'rahim', 'correct horse');

        expect(find.byType(DashboardAnalyticsScreen), findsOneWidget);
        expect(find.byType(LoginScreen), findsNothing);
        expect(
          await const FlutterSecureStorage().read(key: 'access_token'),
          'access-1',
        );
        // Requests after sign-in carry the new token.
        final after = server.requests
            .skipWhile((r) => !r.path.endsWith(ApiEndpoints.login))
            .skip(1);
        expect(after, isNotEmpty);
        expect(
          after.every((r) => r.headers['Authorization'] == 'Bearer access-1'),
          isTrue,
        );
        await clearToasts(tester);
      },
    );
  });

  testWidgets('a saved session goes straight to the dashboard', (tester) async {
    final server = await startApp(tester, signedIn: true);
    expect(find.byType(DashboardAnalyticsScreen), findsOneWidget);
    expect(
      server.requests.where((r) => r.path.endsWith(ApiEndpoints.login)),
      isEmpty,
    );
    await clearToasts(tester);
  });

  testWidgets('logging out ends the session on the server and on the phone', (
    tester,
  ) async {
    final server = await startApp(tester, signedIn: true);
    await _logOut(tester);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      server.requests.where((r) => r.path.endsWith(ApiEndpoints.logout)),
      hasLength(1),
    );
    expect(
      await const FlutterSecureStorage().read(key: 'access_token'),
      isNull,
    );
    expect(await const FlutterSecureStorage().read(key: 'user_data'), isNull);
    await clearToasts(tester);
  });

  testWidgets('a session the server no longer accepts signs out', (
    tester,
  ) async {
    final server = _server()
      // Every request is unauthorised and the refresh token is refused too.
      ..handle(
        (r) => r.path.endsWith(ApiEndpoints.tokenRefresh)
            ? const FakeResponse(401, {'detail': 'Token is blacklisted'})
            : r.path.endsWith(ApiEndpoints.logout)
            ? null
            : const FakeResponse(401, {'detail': 'Given token not valid'}),
      );
    await startApp(tester, signedIn: true, server: server);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      server.requests.where((r) => r.path.endsWith(ApiEndpoints.tokenRefresh)),
      isNotEmpty,
    );
    expect(
      await const FlutterSecureStorage().read(key: 'access_token'),
      isNull,
    );
    await clearToasts(tester);
  });
}
