import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/app/bootstrap.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:provider/provider.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_server.dart';

/// Boots the real app, with every one of its providers, against a fake server.
void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('a signed-out start goes from the splash to the login screen', (
    tester,
  ) async {
    final server = FakeServer();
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
    // The splash waits a second, then the login screen fades in.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    // The app's own ApiService talks through the Dio handed in, and the
    // splash's session check went to the fake server.
    final api = tester.element(find.byType(LoginScreen)).read<ApiService>();
    expect(api.dio.httpClientAdapter, same(server));
  });
}
