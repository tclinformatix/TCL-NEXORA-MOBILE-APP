// Temporary: the Phase 3.4 screens in the Windows app, with real fonts, at the
// Windows display scales 100% and 150%. ignore_for_file: avoid_print
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/employees/utils/employee_widgets.dart';
import 'package:nexora/screens/employees/utils/working_location_transfer_widgets.dart';
import 'package:nexora/screens/offboarding/utils/resignation_widgets.dart';
import 'package:nexora/screens/offboarding/utils/termination_widgets.dart';
import 'package:nexora/widgets/layout/master_detail_layout.dart';
import 'package:toastification/toastification.dart';

import '../test/helpers/fake_server.dart';
import '../test/helpers/route_arguments.dart';
import '../test/helpers/sample_backend.dart';
import '../test/helpers/signed_in_app.dart';

const _shots = String.fromEnvironment('SHOTS_DIR');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Directory(_shots).createSync(recursive: true);
  for (final ratio in [1.0, 1.5]) {
    testWidgets('phase 3.4 screens at x$ratio', (t) async {
      signIn();
      t.view.devicePixelRatio = ratio;
      t.view.physicalSize = const Size(1280, 720) * ratio;
      addTearDown(t.view.reset);
      final server = FakeServer();
      serveSampleData(server);
      grantEverything(server);
      var cur = 'start';
      final problems = <String>{};
      final old = FlutterError.onError;
      FlutterError.onError = (d) =>
          problems.add('$cur: ${d.exceptionAsString().split('\n').first}');
      addTearDown(() => FlutterError.onError = old);
      Future<void> wait([int n = 8]) async {
        for (var i = 0; i < n; i++) {
          await t.pump(const Duration(milliseconds: 250));
        }
      }

      Future<void> shot(String n) async {
        final layer = t.binding.renderViews.first.debugLayer! as OffsetLayer;
        await t.runAsync(() async {
          final img = await layer.toImage(Offset.zero & t.view.physicalSize);
          final b = await img.toByteData(format: ui.ImageByteFormat.png);
          await File(
            '$_shots/x${ratio}_$n.png',
          ).writeAsBytes(b!.buffer.asUint8List());
        });
      }

      final nav = AppRoutes.navigatorKey;
      Future<void> home() async {
        toastification.dismissAll();
        nav.currentState!.popUntil((r) => r.isFirst);
        await wait(4);
      }

      Future<void> open(String route) async {
        await home();
        cur = route;
        nav.currentState!.pushNamed(route, arguments: argumentsFor(route));
        await wait(10);
      }

      await pumpSignedInApp(t, server);
      await wait();
      print('CHK os=${Platform.operatingSystem} ratio=$ratio');

      final pane = find.byType(DetailsPaneScope);
      for (final (route, name, card) in [
        (AppRoutes.employeesEmployeeList, 'employees', EmployeeListCard),
        (
          AppRoutes.employeeWorkingLocationTransferManagement,
          'transfers_hr',
          WorkingLocationTransferListCard,
        ),
        (
          AppRoutes.myWorkingLocationTransferRequests,
          'transfers_my',
          WorkingLocationTransferListCard,
        ),
        (
          AppRoutes.employeeResignationManagement,
          'resign_hr',
          ResignationListCard,
        ),
        (AppRoutes.myResignationRequests, 'resign_my', ResignationListCard),
        (
          AppRoutes.employeeTerminationManagement,
          'terminations',
          TerminationListCard,
        ),
      ]) {
        await open(route);
        await shot(name);
        final cards = find.byType(card).hitTestable();
        if (cards.evaluate().isEmpty) {
          print('CHK $name: no rows in the sample data');
          continue;
        }
        final page = ModalRoute.of(t.element(cards.first))!;
        await t.tap(cards.first);
        await wait();
        expect(page.isCurrent, isTrue, reason: '$name: the tap pushed a page');
        expect(pane, findsOneWidget, reason: '$name: no details pane');
        await shot('${name}_pane');
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await wait();
        expect(pane, findsNothing, reason: '$name: Esc left the pane open');
        print('CHK $name pane opens beside the list, Esc closes it');
      }

      for (final (route, name) in [
        (AppRoutes.employeeHierarchyInsights, 'insights'),
        (AppRoutes.employeeBenefits, 'benefits'),
      ]) {
        await open(route);
        await shot(name);
        print('CHK $name shown');
      }
      await home();
      print('CHK PROBLEMS ${problems.length}: ${problems.join(' || ')}');
      expect(problems, isEmpty);
    }, timeout: const Timeout(Duration(minutes: 8)));
  }
}
