import 'package:flutter/material.dart';
import 'package:nexora/screens/accounting/accounting_configuration.dart';
import 'package:nexora/screens/accounting/chart_of_accounts.dart';
import 'package:nexora/screens/accounting/voucher_management.dart';
import 'package:nexora/screens/accounting/voucher_type_management.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:nexora/screens/auth/reset_password_screen.dart';
import 'package:nexora/screens/auth/signup_screen.dart';
import 'package:nexora/screens/auth/verify_email_screen.dart';
import 'package:nexora/screens/employees/add_employee_screen.dart';
import 'package:nexora/screens/salaryAdvance/salary_advance_settings.dart';
import 'package:nexora/screens/salaryAdvance/salary_advance_signatory_layers.dart';
import 'package:nexora/screens/settings_screen.dart';
import 'package:nexora/screens/splash_screen.dart';
import 'package:nexora/screens/dashboards/dashboard_analytics_screen.dart';
import 'package:nexora/screens/employees/employee_list_screen.dart';
import 'package:nexora/screens/not_found_screen.dart';

import '../screens/accounting/voucher_details.dart';
import '../screens/salaryAdvance/salary_advance_approval.dart';
import '../screens/salaryAdvance/salary_advance_management.dart';

/// The app routes class.
///
/// It contains the whole routing setup for the app.
class AppRoutes {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static const String splash = '/';

  // Auth Routes
  static const String login = '/login';
  static const String signup = '/signup';
  static const String verifyEmail = '/verify-email';
  static const String home = '/home';
  static const String resetPassword = '/reset-password';

  // Dashboards Routes
  static const String dashboardsAnalytics = '/dashboards/analytics';

  // Employees Routes
  static const String employeesEmployeeList = '/employees/employee-list';
  static const String employeesAddEmployee = '/employees/add-employee';

  // Salary Advance Routes
  static const String salaryAdvanceSettings = '/salary-advance/salary-advance-settings';
  static const String salaryAdvanceSignatoryLayer = '/salary-advance/salary-advance-signatory-layer';
  static const String salaryAdvanceApproval = '/salary-advance/salary-advance-approval';
  static const String salaryAdvanceManagement = '/salary-advance/salary-advance-management';

  // Accounting Routes
  static const String accountingConfiguration = '/accounting/accounting-configuration';
  static const String accountingChartOfAccounts = '/accounting/chart-of-accounts';
  static const String accountingVoucherTypeManagement = '/accounting/voucher-type-management';
  static const String accountingVoucherManagement = '/accounting/voucher-management';
  static const String accountingVoucherDetails = '/accounting/voucher-details';


  // General
  static const String settings = '/settings';



  static String featureRoute({required String groupKey, String? featureName}) {
    return '$groupKey/${featureName ?? ''}';
  }

  static bool isUnknownRoute(String route) {
    return !AppRoutes.routes.containsKey(route);
  }

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    final name = settings.name;
    if (name == null || name.isEmpty) return null;

    if (isUnknownRoute(name)) {
      String? title;
      final args = settings.arguments;
      if (args is Map && args['title'] is String) {
        title = args['title'] as String;
      }

      return MaterialPageRoute(
        settings: settings,
        builder: (context) => NotFoundScreen(
          currentRoute: name,
          title: title ?? _titleFromDynamicRoute(name),
        ),
      );
    }

    return null;
  }

  static String resolveRoute(String groupKey, String featureName) {

    if (groupKey == 'dashboards') {
      if (featureName == 'analytics') return AppRoutes.dashboardsAnalytics;
    }
    if (groupKey == 'employees') {
      if (featureName == 'employee-list') return AppRoutes.employeesEmployeeList;
      if (featureName == 'add-employee') return AppRoutes.employeesAddEmployee;
    }
    if (groupKey == 'salary-advance') {
      if (featureName == 'salary-advance-settings') return AppRoutes.salaryAdvanceSettings;
      if (featureName == 'salary-advance-signatory-layer') return AppRoutes.salaryAdvanceSignatoryLayer;
      if (featureName == 'salary-advance-approval') return AppRoutes.salaryAdvanceApproval;
      if (featureName == 'salary-advance-management') return AppRoutes.salaryAdvanceManagement;
    }
    if (groupKey == 'accounting') {
      if (featureName == 'accounting-configuration') return AppRoutes.accountingConfiguration;
      if (featureName == 'chart-of-accounts') return AppRoutes.accountingChartOfAccounts;
      if (featureName == 'voucher-type-management') return AppRoutes.accountingVoucherTypeManagement;
      if (featureName == 'voucher-management') return AppRoutes.accountingVoucherManagement;
      if (featureName == 'voucher-details') return AppRoutes.accountingVoucherDetails;
    }

    return featureRoute(groupKey: groupKey, featureName: featureName);
  }

  static String _titleFromDynamicRoute(String route) {
    final trimmed = route.startsWith('/') ? route.substring(1) : route;
    final parts = trimmed.split('/');
    if (parts.length >= 3) {
      final feature = parts[2];
      return feature
          .split('-')
          .where((p) => p.isNotEmpty)
          .map((p) => p.length == 1 ? p.toUpperCase() : '${p[0].toUpperCase()}${p.substring(1)}')
          .join(' ');
    }
    return 'Feature';
  }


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

    salaryAdvanceSettings: (context) => const SalaryAdvanceSettings(),
    salaryAdvanceSignatoryLayer: (context) => const SalaryAdvanceSignatoryLayers(),
    salaryAdvanceApproval: (context) => const SalaryAdvanceApproval(),
    salaryAdvanceManagement: (context) => const SalaryAdvanceManagement(),

    accountingConfiguration: (context) => const AccountingConfiguration(),
    accountingChartOfAccounts: (context) => const ChartOfAccounts(),
    accountingVoucherTypeManagement: (context) => const VoucherTypeManagement(),
    accountingVoucherManagement: (context) => const VoucherManagement(),
    accountingVoucherDetails: (context) {
      String args = ModalRoute.of(context)?.settings.arguments as String;
      return VoucherDetails(voucherUuid: args,);
    },

    settings: (context) => const SettingsScreen(),
  };
}
