import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/bootstrap.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:provider/provider.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_server.dart';
import '../helpers/signed_in_app.dart';

class _CountingNotifications extends QuietNotificationService {
  int asked = 0;

  @override
  Future<void> requestPermissions() async => asked++;
}

/// Boots the real app, with every one of its providers, against a fake server.
void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('a signed-out start goes from the splash to the login screen', (
    tester,
  ) async {
    final server = FakeServer();
    final notifications = _CountingNotifications();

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
    // The splash waits a second, then the login screen fades in.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Nobody is asked about notifications before signing in.
    expect(notifications.asked, 0);
    // The app's own ApiService talks through the Dio handed in, and the
    // splash's session check went to the fake server.
    final api = tester.element(find.byType(LoginScreen)).read<ApiService>();
    expect(api.dio.httpClientAdapter, same(server));
  });

  testWidgets('a signed-in start asks about notifications, once', (
    tester,
  ) async {
    signIn();
    final server = FakeServer();
    grantEverything(server);
    final notifications = _CountingNotifications();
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
    await tester.pump();
    expect(notifications.asked, 0, reason: 'still on the splash');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(notifications.asked, 1);

    AppRoutes.navigatorKey.currentState!.pushNamed(AppRoutes.settings);
    await tester.pumpAndSettle();
    expect(notifications.asked, 1);
  });

  testWidgets('leaving the splash early leaves no timer behind', (
    tester,
  ) async {
    final notifications = QuietNotificationService();
    await tester.pumpWidget(
      buildApp(
        themeProvider: ThemeProvider(),
        notificationService: notifications,
        pushService: PushService(
          transport: OffPushTransport(),
          notifications: notifications,
        ),
        dio: FakeServer().dio(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    // The test binding fails the test over a timer still pending at its end.
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
