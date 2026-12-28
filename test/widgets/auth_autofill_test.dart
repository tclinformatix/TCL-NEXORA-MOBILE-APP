import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/repositories/auth_repository.dart';
import 'package:nexora/repositories/common_properties_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:nexora/screens/auth/reset_password_screen.dart';
import 'package:nexora/screens/auth/signup_screen.dart';
import 'package:nexora/screens/auth/verify_email_screen.dart';
import 'package:nexora/screens/change_password_screen.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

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

const _signedIn = <String, dynamic>{
  'access': 'access-token',
  'refresh': 'refresh-token',
  'user': _user,
  'super_user': false,
};

const _mustChange = <String, dynamic>{
  'password_change_required': true,
  'access': 'restricted-token',
  'user': _user,
  'super_user': false,
  'message': 'Please set a new password to continue.',
};

class _Server implements HttpClientAdapter {
  (int, Map<String, dynamic>) login = (200, _signedIn);
  (int, Map<String, dynamic>) signup = (
    201,
    {'user_id': 'u-1', 'message': 'Created.'},
  );
  (int, Map<String, dynamic>) changePassword = (200, _signedIn);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final (status, body) = switch (options.path) {
      ApiEndpoints.login => login,
      ApiEndpoints.signup => signup,
      ApiEndpoints.changePassword => changePassword,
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
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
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
              AppRoutes.verifyEmail: (_) =>
                  const Scaffold(body: Text('verify')),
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

Iterable<String>? _hints(WidgetTester tester, String label) =>
    tester.widget<TextField>(_field(label)).autofillHints;

/// The `shouldSave` of every `TextInput.finishAutofillContext` sent to the
/// platform since the log was last cleared.
List<Object?> _finished(WidgetTester tester) => [
  for (final call in tester.testTextInput.log)
    if (call.method == 'TextInput.finishAutofillContext') call.arguments,
];

/// Lets a request answer and its toast run out.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

Finder get _primaryButton =>
    find.byWidgetPredicate((widget) => widget is ElevatedButton);

Future<void> _signIn(WidgetTester tester, _App app) async {
  await tester.enterText(_field('Employee ID or Email'), 'EMP-001');
  await tester.enterText(_field('Password'), 'Secret-pass-1');
  await tester.pump();
  tester.testTextInput.log.clear();
  await tester.tap(_primaryButton);
  await _settle(tester);
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('Sign In', () {
    testWidgets('marks the fields as a username and a password', (
      tester,
    ) async {
      await _App().open(tester, const LoginScreen());

      expect(_hints(tester, 'Employee ID or Email'), [AutofillHints.username]);
      expect(_hints(tester, 'Password'), [AutofillHints.password]);
    });

    testWidgets('keeps both fields in one group that never saves on its own', (
      tester,
    ) async {
      await _App().open(tester, const LoginScreen());

      final group = tester.widget<AutofillGroup>(
        find.ancestor(
          of: _field('Password'),
          matching: find.byType(AutofillGroup),
        ),
      );
      expect(group.onDisposeAction, AutofillContextAction.cancel);
      expect(
        find.descendant(
          of: find.byWidget(group),
          matching: _field('Employee ID or Email'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('offers to save the credentials once they are accepted', (
      tester,
    ) async {
      final app = _App();
      await app.open(tester, const LoginScreen());

      await _signIn(tester, app);

      expect(app.auth.isAuthenticated, isTrue);
      expect(_finished(tester), contains(true));
    });

    testWidgets('does not offer to save refused credentials', (tester) async {
      final app = _App()
        ..server.login = (401, {'detail': 'Invalid credentials'});
      await app.open(tester, const LoginScreen());

      await _signIn(tester, app);

      expect(app.auth.isAuthenticated, isFalse);
      expect(_finished(tester), isNot(contains(true)));
    });

    testWidgets('does not offer to save a default password', (tester) async {
      final app = _App()..server.login = (200, _mustChange);
      await app.open(tester, const LoginScreen());

      await _signIn(tester, app);

      expect(find.text('new password'), findsOneWidget);
      // The group is disposed with the screen: that must cancel, not commit.
      expect(_finished(tester), isNot(contains(true)));
    });
  });

  group('Sign Up', () {
    Future<void> submit(WidgetTester tester) async {
      await tester.tap(find.byType(Checkbox));
      await tester.enterText(_field('Employee ID or Email'), 'EMP-001');
      await tester.enterText(_field('Password'), 'Password1!');
      await tester.enterText(_field('Confirm Password'), 'Password1!');
      await tester.pump();
      tester.testTextInput.log.clear();
      await tester.tap(_primaryButton);
      await _settle(tester);
    }

    testWidgets('marks the username and the new password', (tester) async {
      await _App().open(tester, const SignupScreen());

      expect(_hints(tester, 'Employee ID or Email'), [AutofillHints.username]);
      expect(_hints(tester, 'Password'), [AutofillHints.newPassword]);
      expect(_hints(tester, 'Confirm Password'), [AutofillHints.newPassword]);
    });

    testWidgets('offers to save the credentials of a created account', (
      tester,
    ) async {
      final app = _App();
      await app.open(tester, const SignupScreen());

      await submit(tester);

      expect(find.text('verify'), findsOneWidget);
      expect(_finished(tester), contains(true));
    });

    testWidgets('does not offer to save when the account was refused', (
      tester,
    ) async {
      final app = _App()..server.signup = (400, {'error': 'Already exists.'});
      await app.open(tester, const SignupScreen());

      await submit(tester);

      expect(find.text('verify'), findsNothing);
      expect(_finished(tester), isNot(contains(true)));
    });
  });

  group('Set a new password', () {
    Future<_App> open(WidgetTester tester) async {
      final app = _App()..server.login = (200, _mustChange);
      await tester.runAsync(() => app.auth.signIn('EMP-001', 'ACME@EMP-001'));
      await app.open(tester, const ChangePasswordScreen(mustChange: true));
      return app;
    }

    Future<void> submit(WidgetTester tester) async {
      await tester.enterText(_field('Current Password'), 'ACME@EMP-001');
      await tester.enterText(_field('New Password'), 'Brand-new-9');
      await tester.enterText(_field('Confirm New Password'), 'Brand-new-9');
      await tester.pump();
      tester.testTextInput.log.clear();
      await tester.tap(find.text('Update Password'));
      await _settle(tester);
    }

    testWidgets('marks the old password and the new one', (tester) async {
      await open(tester);

      expect(_hints(tester, 'Current Password'), [AutofillHints.password]);
      expect(_hints(tester, 'New Password'), [AutofillHints.newPassword]);
      expect(_hints(tester, 'Confirm New Password'), [
        AutofillHints.newPassword,
      ]);
    });

    testWidgets('offers to save the new password once it is accepted', (
      tester,
    ) async {
      final app = await open(tester);

      await submit(tester);

      expect(app.auth.isAuthenticated, isTrue);
      expect(_finished(tester), contains(true));
    });

    testWidgets('does not offer to save a refused one', (tester) async {
      final app = await open(tester);
      app.server.changePassword = (
        400,
        {'error': 'This password is too common.'},
      );

      await submit(tester);

      expect(app.auth.isAuthenticated, isFalse);
      expect(_finished(tester), isNot(contains(true)));
    });
  });

  testWidgets('Reset Password marks the identifier as a username', (
    tester,
  ) async {
    await _App().open(tester, const ResetPasswordScreen());

    expect(_hints(tester, 'Employee ID or Email'), [AutofillHints.username]);
  });

  testWidgets('Verify Email marks the code as a one-time code', (tester) async {
    await _App().open(tester, const VerifyEmailScreen(userId: 'u-1'));

    expect(_hints(tester, 'Verification Code'), [AutofillHints.oneTimeCode]);
  });
}
