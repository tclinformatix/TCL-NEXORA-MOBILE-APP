import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/repositories/auth_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/auth/signup_screen.dart';
import 'package:nexora/screens/auth/verify_email_screen.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/form_validators.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

/// What `verify-email/` answers: the tokens and the user, whose `last_login` is
/// null until they first sign in.
const _verified = <String, dynamic>{
  'access': 'access-token',
  'refresh': 'refresh-token',
  'user': {
    'id': 'u-1',
    'employee_id': 'EMP-001',
    'company_id': 1,
    'username': 'EMP-001',
    'email': '',
    'is_staff': false,
    'is_active': true,
    'is_verified': true,
    'date_joined': '2026-11-30T10:00:00+06:00',
    'last_login': null,
    'is_employee': true,
  },
  'super_user': false,
  'message': 'Email verified successfully.',
};

class _Api extends Fake implements ApiService {
  final List<String> requests = [];

  /// Held back until the test completes it, when set.
  Completer<void>? gate;

  @override
  Stream<void> get onForcedLogout => const Stream.empty();

  @override
  Future<Response<dynamic>> post(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParams,
    bool requiresAuth = false,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async {
    requests.add(endpoint);
    await gate?.future;
    final (status, body) = switch (endpoint) {
      ApiEndpoints.signup => (201, {'user_id': 'u-1', 'message': 'Created.'}),
      ApiEndpoints.verifyEmail => (200, _verified),
      _ => (200, {'message': 'Sent.'}),
    };
    return Response(
      requestOptions: RequestOptions(path: endpoint),
      statusCode: status,
      data: Map<String, dynamic>.of(body),
    );
  }
}

AuthProvider _provider(_Api api) => AuthProvider(
  authRepository: AuthRepository(apiService: api, authStorage: AuthStorage()),
  apiService: api,
);

Future<void> _open(WidgetTester tester, _Api api, Widget screen) async {
  tester.view.physicalSize = const Size(600, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => _provider(api)),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: screen,
          routes: {
            AppRoutes.verifyEmail: (_) => const Scaffold(body: Text('verify')),
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is CustomTextFormField && widget.label == label,
  ),
  matching: find.byType(TextField),
);

Finder get _createButton =>
    find.byWidgetPredicate((widget) => widget is ElevatedButton);

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('verifying the email signs the user in, and it lasts', () async {
    final api = _Api();
    final provider = _provider(api);

    expect(
      await provider.verifyEmail(userId: 'u-1', verificationCode: '123456'),
      isTrue,
    );
    expect(provider.currentUser?.username, 'EMP-001');
    expect(provider.currentUser?.isSuperUser, isFalse);

    // As on the next launch.
    final relaunched = _provider(api);
    await relaunched.checkAuth();
    expect(relaunched.isAuthenticated, isTrue);
    expect(relaunched.currentUser?.username, 'EMP-001');
    expect(relaunched.currentUser?.lastLogin, isNull);
  });

  test('a new password only needs to be 8 characters long', () {
    for (final password in [
      'password',
      'Password1!',
      'P@ssw0rd!',
      '12345678',
    ]) {
      expect(PasswordValidation.validateNewPassword(password), isNull);
    }
    expect(
      PasswordValidation.validateNewPassword('1234567'),
      'Password must be at least 8 characters',
    );
  });

  testWidgets('checks the match on the field and sends only once', (
    tester,
  ) async {
    final api = _Api()..gate = Completer<void>();
    await _open(tester, api, const SignupScreen());

    await tester.tap(find.byType(Checkbox));
    await tester.enterText(_field('Employee ID or Email'), 'EMP-001');
    await tester.enterText(_field('Password'), 'Password1!');
    await tester.enterText(_field('Confirm Password'), 'Password2!');
    await tester.pump();
    expect(find.text('Passwords must match'), findsOneWidget);
    await tester.tap(_createButton);
    await tester.pump();
    expect(api.requests, isEmpty);

    await tester.enterText(_field('Confirm Password'), 'Password1!');
    await tester.pump();
    expect(find.text('Passwords must match'), findsNothing);
    await tester.tap(_createButton);
    await tester.pump();
    expect(tester.widget<ElevatedButton>(_createButton).onPressed, isNull);
    await tester.tap(_createButton);
    expect(api.requests, [ApiEndpoints.signup]);

    api.gate!.complete();
    await _settleToasts(tester);
    await tester.pumpAndSettle();
    expect(find.text('verify'), findsOneWidget);
  });

  testWidgets('shows the expiry for a code sent on the way here', (
    tester,
  ) async {
    await _open(tester, _Api(), const VerifyEmailScreen(userId: 'u-1'));

    expect(find.textContaining('The code will expire at'), findsOneWidget);
  });

  testWidgets('shows no expiry for an old code until one is resent', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    await AuthStorage().savePendingUserId('u-1');
    final api = _Api();
    await _open(tester, api, const VerifyEmailScreen());

    expect(find.textContaining('The code will expire'), findsNothing);

    await tester.tap(find.text("Didn't receive code? Resend"));
    await _settleToasts(tester);

    expect(api.requests, [ApiEndpoints.resendVerification]);
    expect(find.textContaining('The code will expire at'), findsOneWidget);
  });
}
