import 'package:flutter/material.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:nexora/screens/auth/reset_password_screen.dart';
import 'package:nexora/screens/auth/signup_screen.dart';
import 'package:nexora/screens/auth/verify_email_screen.dart';
import 'package:nexora/screens/employees/add_employee_screen.dart';
import 'package:nexora/screens/splash_screen.dart';
import 'package:nexora/screens/dashboards/dashboard_analytics_screen.dart';
import 'package:nexora/screens/employees/employee_list_screen.dart';

/// The app routes class.
///
/// It contains the whole routing setup for the app.
class AppRoutes {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static const String splash = '/';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String verifyEmail = '/verify-email';
  static const String home = '/home';
  static const String resetPassword = '/reset-password';
  static const String dashboardsAnalytics = '/dashboards/analytics';

  static const String employeesEmployeeList = '/employees/employee-list';
  static const String employeesAddEmployee = '/employees/add-employee';


  static Map<String, WidgetBuilder> get routes => {
    splash: (context) => const SplashScreen(),
    login: (context) => const LoginScreen(),
    signup: (context) => const SignupScreen(),
    verifyEmail: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      return VerifyEmailScreen(userId: args is String ? args : null);
    },
    resetPassword: (context) => const ResetPasswordScreen(),

    home: (context) => const DashboardAnalyticsScreen(),
    dashboardsAnalytics: (context) => const DashboardAnalyticsScreen(),

    employeesEmployeeList: (context) => const EmployeeListScreen(),
    employeesAddEmployee: (context) => const AddEmployeeScreen(),
  };
}
