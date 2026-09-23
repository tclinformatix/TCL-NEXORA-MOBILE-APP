import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/widgets/loaders/image_spinner.dart';
import 'package:provider/provider.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/routes/app_routes.dart';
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
  @override
  void initState() {
    super.initState();
    _initializeApp();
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

    Timer(const Duration(seconds: 1), () {
      if (mounted) {
        if (authProvider.isAuthenticated) {
          Navigator.pushReplacementNamed(context, AppRoutes.salaryAdvanceManagement);
        } else {
          Navigator.pushReplacementNamed(context, AppRoutes.login);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ThemeProvider themeProvider = context.watch<ThemeProvider>();

    return Scaffold(
      backgroundColor: themeProvider.isDarkMode ?
      AppTheme.tertiaryBackgroundColorDark : AppTheme.tertiaryBackgroundColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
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
                width: 150,
              ),
            )
            // const SizedBox(height: 24),
            // const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
