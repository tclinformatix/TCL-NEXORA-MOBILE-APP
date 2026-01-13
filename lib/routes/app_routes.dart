import 'package:flutter/material.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:nexora/screens/auth/reset_password_screen.dart';
import 'package:nexora/screens/auth/signup_screen.dart';
import 'package:nexora/screens/splash_screen.dart';
import 'package:nexora/screens/home_screen.dart';

/// The app routes class.
///
/// It contains the whole routing setup for the app.
class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String home = '/home';
  static const String resetPassword = '/reset-password';


  static Map<String, WidgetBuilder> get routes => {
        splash: (context) => const SplashScreen(),
        login: (context) => const LoginScreen(),
        signup: (context) => const SignupScreen(),
        home: (context) => const HomeScreen(),
        resetPassword: (context) => const ResetPasswordScreen(),
      };
}
