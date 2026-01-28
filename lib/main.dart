import 'package:flutter/material.dart';
import 'package:nexora/modals/employees/employeeList/employee_export_data_provider.dart';
import 'package:provider/provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:toastification/toastification.dart';

import 'repositories/auth_repository.dart';
import 'repositories/business_company_repository.dart';
import 'repositories/employee_repository.dart';
import 'providers/employeeProviders/employee_provider.dart';
import 'providers/employeeProviders/employee_newcomer_termination_analytics_provider.dart';
import 'providers/businessCompanyProviders/business_company_provider.dart';
import 'services/download_manager.dart';
import 'services/api_service.dart';
import 'services/auth_storage.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final notificationService = NotificationService();
  await notificationService.initialize();
  await notificationService.requestPermissions();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        Provider(create: (_) => AuthStorage()),
        Provider.value(value: notificationService),
        Provider(
          create: (context) => ApiService(
            authStorage: context.read<AuthStorage>(),
          ),
          dispose: (_, apiService) => apiService.dispose(),
        ),
        Provider(
          create: (context) => DownloadManager(
            dio: context.read<ApiService>().dio,
            notifications: context.read<NotificationService>(),
          ),
        ),
        Provider(
          create: (context) => AuthRepository(
            apiService: context.read<ApiService>(),
            authStorage: context.read<AuthStorage>(),
          ),
        ),
        Provider(
          create: (context) => EmployeeRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => BusinessCompanyRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => AuthProvider(
            authRepository: context.read<AuthRepository>(),
            apiService: context.read<ApiService>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => EmployeeProvider(
            employeeRepository: context.read<EmployeeRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => EmployeeNewcomerTerminationAnalyticsProvider(
            employeeRepository: context.read<EmployeeRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => EmployeeExportDataProvider(
            employeeRepository: context.read<EmployeeRepository>(),
            downloadManager: context.read<DownloadManager>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => BusinessCompanyProvider(
            repository: context.read<BusinessCompanyRepository>(),
          ),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();

    return ToastificationWrapper(
      child: MaterialApp(
        title: 'Nexora',
        debugShowCheckedModeBanner: false,
        navigatorKey: AppRoutes.navigatorKey,
        themeMode: themeProvider.themeMode,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        initialRoute: AppRoutes.splash,
        routes: AppRoutes.routes,
      ),
    );
  }
}
