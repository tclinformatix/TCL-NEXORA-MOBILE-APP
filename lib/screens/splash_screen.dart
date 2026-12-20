import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:shimmer/shimmer.dart';

/// The splash screen.
///
/// It consists of all the operations necessary to execute before app launch.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  /// Long enough for the logo to be seen; the session check runs meanwhile.
  static const _minimumTime = Duration(seconds: 1);

  Timer? _minimumTimer;
  final _minimumShown = Completer<void>();

  @override
  void initState() {
    super.initState();
    _minimumTimer = Timer(_minimumTime, _minimumShown.complete);
    _initializeApp();
  }

  @override
  void dispose() {
    _minimumTimer?.cancel();
    super.dispose();
  }

  /// The initialization process.
  ///
  /// It checks if the user is already authenticated.
  /// If so, it navigates to the home screen,
  /// otherwise it navigates to the login screen.
  Future<void> _initializeApp() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    await authProvider.checkAuth();

    if (!mounted) return;
    final commonPropertiesProvider = context.read<CommonPropertiesProvider>();
    if (authProvider.isAuthenticated) {
      await commonPropertiesProvider.fetch(force: true);
    } else {
      commonPropertiesProvider.clear();
    }

    await _minimumShown.future;
    if (!mounted) return;
    if (authProvider.isAuthenticated) {
      // The dashboard, or AppNavigation.devLaunchRoute in debug builds.
      AppNavigation.launch(useDevLaunchRoute: true);
      return;
    }
    // Slow fade so the shared logo Hero flight is clearly visible.
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        settings: const RouteSettings(name: AppRoutes.login),
        transitionDuration: const Duration(milliseconds: 800),
        reverseTransitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, _, _) => const LoginScreen(),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeInOut),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark ?
        AppTheme.tertiaryBackgroundColorDark : AppTheme.tertiaryBackgroundColor,
      body: Center(
        child: Hero(
          tag: 'nexora-logo',
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/logos/nexora_logo_no_text.png',
                width: 150,
                height: 150,
              ),

              const SizedBox(height: 24),

              Shimmer.fromColors(
                baseColor: Theme.of(context).brightness == Brightness.dark ? Colors.white38 : Colors.black12,
                highlightColor: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.black45,
                child: Image.asset(
                  'assets/logos/nexora_logo_only_text.png',
                  width: 180,
                ),
              )
              // const SizedBox(height: 24),
              // const CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
