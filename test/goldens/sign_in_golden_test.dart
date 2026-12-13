import 'package:alchemist/alchemist.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:provider/provider.dart';

import '../helpers/my_advance_fixtures.dart' show FakeAuthProvider;
import 'golden_frames.dart';

class _SignedOut extends FakeAuthProvider {
  @override
  AuthStatus get status => AuthStatus.unauthenticated;
}

void main() {
  goldenTest(
    'sign-in page',
    fileName: 'sign_in',
    builder: () => screenGroup(
      () => ChangeNotifierProvider<AuthProvider>(
        create: (_) => _SignedOut(),
        child: const LoginScreen(),
      ),
    ),
  );
}
