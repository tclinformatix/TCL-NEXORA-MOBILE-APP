// The smoke tour at every form factor, on a real device or desktop with real
// fonts: the dashboard, the menu, a list, details, a form and the pages known
// to overflow. Saves a screenshot of each stop and reports every overflow.
//
//   flutter test integration_test/form_factor_tour_test.dart -d linux \
//     --dart-define=SHOTS_DIR=/abs/dir
//
// On a phone or tablet see [_viaDriver]; without SHOTS_DIR none are saved.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:toastification/toastification.dart';

import '../test/helpers/fake_server.dart';
import '../test/helpers/form_factors.dart';
import '../test/helpers/route_arguments.dart';
import '../test/helpers/sample_backend.dart';
import '../test/helpers/signed_in_app.dart';

const _shotsDir = String.fromEnvironment('SHOTS_DIR');

/// `driver` hands the screenshots to test_driver/integration_test.dart, for
/// phones, where the app cannot write anywhere that outlives the run:
///   flutter drive --driver test_driver/integration_test.dart \
///     --target integration_test/form_factor_tour_test.dart \
///     --dart-define=SHOTS_DIR=driver   (the driver writes to $SHOTS_OUT)
final _viaDriver = _shotsDir == 'driver';
final _driverShots = <String, String>{};

/// Where a device fetches the test fixtures from, for example
/// `http://10.0.2.2:8765/` with `python3 -m http.server 8765` run in the
/// app's root on the host. Desktop reads them from disk.
const _fixturesUrl = String.fromEnvironment('FIXTURES_URL');

Future<void> _fetchFixtures() async {
  final client = HttpClient();
  final texts = <String, String>{};
  for (final path in [
    'test/fixtures/sample_backend.json',
    'test/fixtures/synthesized_backend.json',
  ]) {
    final request = await client.getUrl(Uri.parse('$_fixturesUrl$path'));
    final response = await request.close();
    texts[path] = await response.transform(utf8.decoder).join();
  }
  client.close();
  fixtureTexts = texts;
}

const _stops = [
  AppRoutes.employeesEmployeeList,
  AppRoutes.employeesEmployeeDetails,
  AppRoutes.employeesAddEmployee,
  AppRoutes.employeeReport,
  AppRoutes.dashboardApprovalReport,
];

Future<void> _shot(WidgetTester tester, String name) async {
  if (_shotsDir.isEmpty) return;
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  // The root layer is in physical pixels.
  final size = tester.view.physicalSize;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & size);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (_viaDriver) {
      _driverShots[name] = base64Encode(bytes!.buffer.asUint8List());
      return;
    }
    await File(
      '$_shotsDir/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
  });
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  if (_fixturesUrl.isNotEmpty) setUpAll(_fetchFixtures);
  if (_viaDriver) {
    tearDownAll(() => binding.reportData = {'shots': _driverShots});
  } else if (_shotsDir.isNotEmpty) {
    Directory(_shotsDir).createSync(recursive: true);
  }

  for (final factor in FormFactor.values) {
    testWidgets('smoke tour at ${factor.name}', (tester) async {
      signIn();
      factor.apply(tester);
      final server = FakeServer();
      serveSampleData(server);
      grantEverything(server);

      var current = 'dashboard';
      final overflows = <String>{};
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        final text = details.exceptionAsString();
        if (text.contains('overflowed')) {
          overflows.add('$current: ${text.split('\n').first}');
          return;
        }
        onError?.call(details);
      };
      addTearDown(() => FlutterError.onError = onError);

      await pumpSignedInApp(tester, server);
      await tester.pump(const Duration(seconds: 2));
      await _shot(tester, '${factor.name}_00_dashboard');

      // Opened the way a person does, from the menu button.
      await tester.tap(
        find.byTooltip('Open navigation menu').hitTestable().first,
      );
      for (var j = 0; j < 4; j++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.byType(Drawer).hitTestable(), findsOneWidget);
      await _shot(tester, '${factor.name}_01_menu');
      tester
          .state<ScaffoldState>(
            find
                .ancestor(
                  of: find.byType(Drawer),
                  matching: find.byType(Scaffold),
                )
                .first,
          )
          .closeDrawer();
      await tester.pump(const Duration(seconds: 1));

      final navigator = AppRoutes.navigatorKey.currentState!;
      for (final (i, route) in _stops.indexed) {
        current = route;
        navigator.pushNamed(route, arguments: argumentsFor(route));
        for (var j = 0; j < 6; j++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        await _shot(
          tester,
          '${factor.name}_${(i + 2).toString().padLeft(2, '0')}'
          '${route.replaceAll('/', '_')}',
        );
        navigator.popUntil((r) => r.isFirst);
        await tester.pump(const Duration(seconds: 1));
      }

      toastification.dismissAll();
      await tester.pump(const Duration(seconds: 3));
      // ignore: avoid_print
      print(
        'OVERFLOWS ${factor.name} (${overflows.length}):\n  '
        '${overflows.join('\n  ')}',
      );
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
