import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../services/download_manager.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import '../services/push/push_service.dart';
import '../services/push/push_transport.dart';
import '../theme/bundled_fonts.dart';
import '../theme/theme_provider.dart';
import '../utils/geo_data_licenses.dart';
import '../widgets/general/session_scope.dart';
import 'app_providers.dart';
import 'nexora_app.dart';

/// Starts the app. Only what the first page cannot do without is waited for;
/// the notification services finish starting behind the splash.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The bundled country / city data (ODbL) must show its credits and licence.
  registerGeoDataLicenses();

  // Fonts come from the app's own assets, never the network.
  useBundledFonts();

  final notificationService = NotificationService();
  // Push notifications belong to the device, so, like the theme, the service is
  // made here and outlives every session. With no Firebase project behind the
  // build it stays off and the rest of the app is unaffected.
  final pushService = PushService(
    transport: FirebasePushTransport(),
    notifications: notificationService,
  );
  final notificationsReady = _start(
    'NotificationService',
    notificationService.initialize,
  );
  unawaited(
    _start(
      'PushService',
      () => pushService.initialize(after: notificationsReady),
    ),
  );

  // Which servers to talk to: the splash asks one of them who is signed in.
  await _start('BackendConfig', BackendConfig.initialize);

  // A device preference, so it is made here, outside the session: signing out
  // must not reload it.
  final themeProvider = ThemeProvider();

  runApp(
    buildApp(
      themeProvider: themeProvider,
      notificationService: notificationService,
      pushService: pushService,
    ),
  );
}

/// Runs [start]; the app goes on without a service that cannot start.
Future<void> _start(String name, Future<void> Function() start) async {
  try {
    await start();
  } catch (e) {
    debugPrint('$name failed to initialize: $e');
  }
}

/// The whole app, with every provider of a session.
///
/// [dio] is the HTTP client every repository talks through; tests hand in one
/// whose adapter fakes the server. [openFile] opens a saved file in another app;
/// tests hand in a fake. [overrides] come after the app's own
/// providers, so a widget below reads an override in place of the provider of
/// the same type (providers above it, such as the repositories, do not).
Widget buildApp({
  required ThemeProvider themeProvider,
  required NotificationService notificationService,
  required PushService pushService,
  Dio? dio,
  FileOpener? openFile,
  List<SingleChildWidget> overrides = const [],
}) =>
    // Everything below is rebuilt on sign-out (see SessionScope).
    SessionScope(
      child: MultiProvider(
        providers: [
          ...appProviders(
            themeProvider: themeProvider,
            notificationService: notificationService,
            pushService: pushService,
            dio: dio,
            openFile: openFile,
          ),
          ...overrides,
        ],
        child: const MyApp(),
      ),
    );
