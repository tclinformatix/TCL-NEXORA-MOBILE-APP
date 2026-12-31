import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/user_model.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/repositories/auth_repository.dart';
import 'package:nexora/repositories/common_properties_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:nexora/screens/change_password_screen.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart' show FakePermissionsProvider;

const _user = <String, dynamic>{
  'id': 'u-1',
  'employee_id': 'EMP-001',
  'company_id': 1,
  'username': 'EMP-001',
  'email': '',
  'is_staff': false,
  'is_active': true,
  'is_verified': true,
  'date_joined': '2026-11-30T10:00:00+06:00',
  'last_login': '2026-11-30T11:00:00+06:00',
  'is_employee': true,
};

/// What `login/` answers while the account is on its default password.
const _mustChange = <String, dynamic>{
  'password_change_required': true,
  'access': 'restricted-token',
  'user': _user,
  'super_user': false,
  'message': 'Please set a new password to continue.',
};

/// What `change-password/` answers: replacements for every earlier token.
const _changed = <String, dynamic>{
  'access': 'new-access',
  'refresh': 'new-refresh',
  'user': _user,
  'super_user': false,
  'message': 'Password changed successfully',
};

class _Server implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  (int, Map<String, dynamic>) change = (200, _changed);
  (int, Map<String, dynamic>) login = (200, _mustChange);

  List<String> get paths => [for (final request in requests) request.path];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) = switch (options.path) {
      ApiEndpoints.login => login,
      ApiEndpoints.changePassword => change,
      _ => (404, const <String, dynamic>{}),
    };
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _App {
  final _Server server = _Server();
  final AuthStorage storage = AuthStorage();
  late final ApiService api = ApiService(authStorage: storage)
    ..dio.httpClientAdapter = server;
  late final AuthProvider auth = AuthProvider(
    authRepository: AuthRepository(apiService: api, authStorage: storage),
    apiService: api,
  );

  Future<void> open(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(600, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          // For the app shell around the screen reached once signed in.
          ChangeNotifierProvider<PermissionsProvider>(
            create: (_) => FakePermissionsProvider(),
          ),
          ChangeNotifierProvider(
            create: (_) => CommonPropertiesProvider(
              repository: CommonPropertiesRepository(apiService: api),
            ),
          ),
        ],
        child: ToastificationWrapper(
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: screen,
            routes: {
              AppRoutes.login: (_) => const Scaffold(body: Text('sign in')),
              AppRoutes.requiredPasswordChange: (_) =>
                  const Scaffold(body: Text('new password')),
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is CustomTextFormField && widget.label == label,
  ),
  matching: find.byType(TextField),
);

/// Lets a request answer and its toast run out.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

Future<void> _submitNewPassword(WidgetTester tester) async {
  await tester.enterText(_field('Current Password'), 'ACME@EMP-001');
  await tester.enterText(_field('New Password'), 'Brand-new-9');
  await tester.enterText(_field('Confirm New Password'), 'Brand-new-9');
  await tester.pump();
  await tester.tap(find.text('Update Password'));
  await _settle(tester);
}

/// Signed in on the default password, and now on the screen it leads to.
Future<_App> _openRequiredScreen(WidgetTester tester) async {
  final app = _App();
  await tester.runAsync(() => app.auth.signIn('EMP-001', 'ACME@EMP-001'));
  await app.open(tester, const ChangePasswordScreen(mustChange: true));
  return app;
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('a default password leads to setting one, signed out still', (
    tester,
  ) async {
    final app = _App();
    await app.open(tester, const LoginScreen());

    await tester.enterText(find.byType(TextField).at(0), 'EMP-001');
    await tester.enterText(find.byType(TextField).at(1), 'ACME@EMP-001');
    await tester.tap(
      find.byWidgetPredicate((widget) => widget is ElevatedButton),
    );
    await _settle(tester);

    expect(find.text('new password'), findsOneWidget);
    expect(app.auth.passwordChangeRequired, isTrue);
    expect(app.auth.isAuthenticated, isFalse);
    expect(await app.storage.readAccessToken(), isNull);
    expect(await app.storage.readUser(), isNull);
  });

  testWidgets('the forgot link sits under the current password', (tester) async {
    final app = _App();
    await app.open(tester, const ChangePasswordScreen());

    final input = tester.getRect(_field('Current Password'));
    final link = tester.getRect(
      find.widgetWithText(TextButton, 'Forgot current password?'),
    );
    expect(link.top, greaterThanOrEqualTo(input.bottom));
    expect(link.right, moreOrLessEquals(input.right, epsilon: 1));
    // Its label sits as close to its field as the next one's does.
    double gap(String label) =>
        tester.getTopLeft(_field(label)).dy -
        tester.getTopLeft(find.textContaining(label, findRichText: true).first).dy;
    expect(gap('Current Password'), gap('New Password'));
  });

  testWidgets('setting it signs the user in', (tester) async {
    final app = await _openRequiredScreen(tester);
    expect(find.text('Set a New Password'), findsWidgets);
    expect(find.text('Forgot current password?'), findsNothing);

    await _submitNewPassword(tester);

    final request = app.server.requests.firstWhere(
      (request) => request.path == ApiEndpoints.changePassword,
    );
    expect(request.headers['Authorization'], 'Bearer restricted-token');
    expect(request.data, {
      'current_password': 'ACME@EMP-001',
      'new_password': 'Brand-new-9',
      'confirm_new_password': 'Brand-new-9',
    });
    expect(app.auth.isAuthenticated, isTrue);
    expect(app.auth.currentUser?.username, 'EMP-001');
    expect(app.auth.passwordChangeRequired, isFalse);
    expect(await app.storage.readAccessToken(), 'new-access');
    expect(await app.storage.readRefreshToken(), 'new-refresh');
    expect((await app.storage.readUser())?.username, 'EMP-001');
  });

  testWidgets('a refused password keeps the screen for another try', (
    tester,
  ) async {
    final app = await _openRequiredScreen(tester);
    app.server.change = (400, {'error': 'This password is too common.'});

    await _submitNewPassword(tester);

    expect(find.text('Update Password'), findsOneWidget);
    expect(app.auth.errorMessage, 'This password is too common.');
    expect(app.auth.passwordChangeRequired, isTrue);
  });

  testWidgets('a lapsed token goes back to Sign In', (tester) async {
    final app = await _openRequiredScreen(tester);
    app.server.change = (401, {'detail': 'Given token not valid'});

    await _submitNewPassword(tester);

    expect(find.text('sign in'), findsOneWidget);
    expect(app.auth.passwordChangeRequired, isFalse);
    expect(app.server.paths, isNot(contains(ApiEndpoints.tokenRefresh)));
  });

  testWidgets('back gives up and returns to Sign In', (tester) async {
    final app = await _openRequiredScreen(tester);

    await tester.tap(find.byTooltip('Back to Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('sign in'), findsOneWidget);
    expect(app.auth.passwordChangeRequired, isFalse);
  });

  testWidgets('is not shown to someone no sign-in sent there', (tester) async {
    final app = _App();

    await app.open(tester, const ChangePasswordScreen(mustChange: true));

    expect(find.text('sign in'), findsOneWidget);
  });

  test('changing it from the menu keeps the replacement tokens', () async {
    final app = _App();
    await app.storage.saveTokens(
      AuthTokens(access: 'old-access', refresh: 'old-refresh'),
    );

    expect(
      await app.auth.changePassword(
        currentPassword: 'Old-pass-1',
        newPassword: 'Brand-new-9',
        confirmNewPassword: 'Brand-new-9',
      ),
      isTrue,
    );

    expect(
      app.server.requests.single.headers['Authorization'],
      'Bearer old-access',
    );
    expect(await app.storage.readAccessToken(), 'new-access');
    expect(await app.storage.readRefreshToken(), 'new-refresh');
    expect(app.auth.currentUser?.username, 'EMP-001');
  });

  group('sign-in autofill', () {
    /// Requests to save the sign-in; leaving the screen sends a cancel
    /// (`false`), which saves nothing.
    int finishes(WidgetTester tester) => tester.testTextInput.log
        .where(
          (call) =>
              call.method == 'TextInput.finishAutofillContext' &&
              call.arguments == true,
        )
        .length;

    Future<void> signIn(WidgetTester tester, _App app) async {
      await app.open(tester, const LoginScreen());
      await tester.enterText(find.byType(TextField).at(0), 'EMP-001');
      await tester.enterText(find.byType(TextField).at(1), 'Some-pass-1');
      tester.testTextInput.log.clear();
      await tester.tap(
        find.byWidgetPredicate((widget) => widget is ElevatedButton),
      );
      await _settle(tester);
    }

    testWidgets('the fields are offered as a username and a password', (
      tester,
    ) async {
      await _App().open(tester, const LoginScreen());
      CustomTextFormField field(String label) => tester.widget(
        find.byWidgetPredicate(
          (widget) => widget is CustomTextFormField && widget.label == label,
        ),
      );
      expect(field('Employee ID or Email').autofillHints, [
        AutofillHints.username,
      ]);
      expect(field('Password').autofillHints, [AutofillHints.password]);
      expect(find.byType(AutofillGroup), findsOneWidget);
    });

    testWidgets('a successful sign-in offers to save it', (tester) async {
      final app = _App()
        ..server.login = (
          200,
          {
            'access': 'a',
            'refresh': 'r',
            'user': _user,
            'super_user': false,
          },
        );
      await signIn(tester, app);
      expect(app.auth.isAuthenticated, isTrue);
      expect(finishes(tester), 1);
    });

    testWidgets('a refused sign-in does not', (tester) async {
      final app = _App()
        ..server.login = (401, {'error': 'Invalid credentials'});
      await signIn(tester, app);
      expect(app.auth.isAuthenticated, isFalse);
      expect(finishes(tester), 0);
    });

    testWidgets('a password that must change is not saved', (tester) async {
      final app = _App();
      await signIn(tester, app);
      expect(app.auth.passwordChangeRequired, isTrue);
      expect(finishes(tester), 0);
    });
  });
}
