// Presses what a person could press on every page, with realistic data behind
// it: each button, menu item and card, one at a time. Whatever that opens (a
// sheet, a dialog, a form, another page) is closed again before the next one,
// and anything that throws is reported with the page and the control.
import 'dart:convert';

import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/bootstrap.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:toastification/toastification.dart';

import '../helpers/app_harness.dart';
import '../helpers/cancelled_file_picker.dart';
import '../helpers/fake_server.dart';
import '../helpers/route_arguments.dart';
import '../helpers/sample_backend.dart';

/// Controls never pressed: they leave the session or the app's frame.
const _leaveAlone = {'Logout', 'Log out', 'Open navigation menu', 'Back'};

/// At most this many controls per page, and per sheet, dialog or page one of
/// them opens.
const _perPage = 30;
const _perOpened = 12;

Finder _pressable() => find
    .byWidgetPredicate(
      (w) =>
          (w is ButtonStyleButton && w.onPressed != null) ||
          (w is IconButton && w.onPressed != null) ||
          (w is FloatingActionButton && w.onPressed != null) ||
          (w is ListTile && w.onTap != null) ||
          (w is InkWell && w.onTap != null) ||
          (w is PopupMenuButton),
    )
    .hitTestable();

String _describe(WidgetTester tester, Element e) {
  final w = e.widget;
  String? text;
  final texts = find.descendant(of: find.byElementPredicate((x) => x == e), matching: find.byType(Text));
  if (texts.evaluate().isNotEmpty) text = (texts.evaluate().first.widget as Text).data;
  final tip = w is IconButton ? w.tooltip : (w is FloatingActionButton ? w.tooltip : null);
  return '${w.runtimeType}(${tip ?? text ?? ''})';
}

/// Crawls the named pages whose index falls in [shard] of [shards].
///
/// A phone by default; [tablet] lays pages out as a tablet does, where many
/// show their wide layout.
void crawlPages({required int shard, required int shards, bool tablet = false}) {
  final names = AppRoutes.routes.keys.where((n) => !notOpenedByName.contains(n)).toList()..sort();
  final mine = [for (var i = 0; i < names.length; i++) if (i % shards == shard) names[i]];

  final device = tablet ? 'tablet' : 'phone';
  testWidgets('pressing everything on ${mine.length} pages throws nothing on a $device (part ${shard + 1}/$shards)', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'access',
      'refresh_token': 'refresh',
      'user_data': jsonEncode({
        'id': 'u-1',
        'employee_id': 'e-1',
        'company_id': 1,
        'username': 'rahim',
        'email': 'rahim@example.com',
        'is_staff': true,
        'is_active': true,
        'is_verified': true,
        'super_user': false,
        'date_joined': '2024-01-01T00:00:00Z',
      }),
    });
    FilePickerPlatform.instance = CancelledFilePicker();
    tester.view.physicalSize = tablet ? const Size(2048, 2732) : const Size(1170, 2532);
    tester.view.devicePixelRatio = tablet ? 2 : 3;
    addTearDown(tester.view.reset);

    // The test font is far wider than the app's; layout has its own tests.
    final onError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      onError?.call(details);
    };
    addTearDown(() => FlutterError.onError = onError);

    final server = FakeServer();
    serveSampleData(server);
    server.on('POST', ApiEndpoints.checkBulkPermissions, (r) {
      final checks = ((r.body as Map)['checks'] as List).cast<Map>();
      return FakeResponse(200, {
        'results': [
          for (final c in checks) {'feature': c['feature_name'], 'action': c['action_name'], 'has_permission': true},
        ],
      });
    });

    final notifications = QuietNotificationService();
    await tester.pumpWidget(
      buildApp(
        themeProvider: ThemeProvider(),
        notificationService: notifications,
        pushService: PushService(transport: OffPushTransport(), notifications: notifications),
        dio: server.dio(),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final failures = <String>{};
    var pressed = 0;
    Future<void> frames(String where) async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
        final e = tester.takeException();
        if (e != null) failures.add('$where: ${e.toString().split('\n').first}');
      }
    }

    NavigatorState nav() => AppRoutes.navigatorKey.currentState!;
    Route<dynamic>? top() {
      Route<dynamic>? current;
      nav().popUntil((r) {
        current = r;
        return true;
      });
      return current;
    }

    for (final name in mine) {
      nav().pushNamed(name, arguments: argumentsFor(name));
      await frames(name);
      final page = top();

      /// Back on the page, with nothing open over it.
      Future<bool> reset() async {
        if (page == null || !page.isActive) return false;
        nav().popUntil((r) => r == page);
        while (page.isCurrent && page.willHandlePopInternally) {
          nav().pop();
        }
        toastification.dismissAll();
        await frames(name);
        return true;
      }

      /// Picks the first choice of every dropdown still empty, as a person
      /// picks a company before anything else shows.
      Future<void> choose(String where) async {
        final chosen = <String>{};
        for (var round = 0; round < 6; round++) {
          final open = find
              .byWidgetPredicate(
                (w) =>
                    w is SearchableDropdown &&
                    w.enabled &&
                    w.selectedValue == null &&
                    (w.values?.isNotEmpty ?? false) &&
                    !chosen.contains(w.label),
              )
              .hitTestable()
              .evaluate()
              .toList();
          if (open.isEmpty) return;
          final dropdown = open.first.widget as SearchableDropdown;
          chosen.add(dropdown.label);
          dropdown.onChanged(dropdown.values!.first);
          await frames('$where › ${dropdown.label} chosen');
        }
      }

      /// Presses the [index]th control there is now; null when there is none.
      Future<String?> press(int index, String where) async {
        final candidates = _pressable().evaluate().toList();
        if (index >= candidates.length) return null;
        final target = candidates[index];
        final label = _describe(tester, target);
        if (_leaveAlone.any(label.contains)) return '';
        try {
          await tester.tap(find.byElementPredicate((e) => e == target), warnIfMissed: false);
        } on Object catch (e) {
          failures.add('$where › $label: could not press: ${e.toString().split('\n').first}');
          return '';
        }
        pressed++;
        await frames('$where › $label');
        return label;
      }

      await choose(name);
      for (var i = 0; i < _perPage; i++) {
        if (!await reset()) break;
        final label = await press(i, name);
        if (label == null) break;
        if (label.isEmpty) continue;
        // Something opened over the page: press what is in it too, opening it
        // afresh each time.
        final opened = top();
        if (opened == null || opened == page) continue;
        // A page reached from this one (a record's details) gets a page's
        // share; a sheet or dialog less.
        final budget = opened is PageRoute ? _perPage : _perOpened;
        for (var j = 0; j < budget; j++) {
          if (!await reset()) break;
          if (await press(i, name) == null) break;
          if (top() == page) break;
          await choose('$name › $label');
          if (await press(j, '$name › $label') == null) break;
        }
      }

      nav().popUntil((r) => r.isFirst);
      toastification.dismissAll();
      await frames('$name (closing)');
    }

    toastification.dismissAll();
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 2));

    expect(failures.toList()..sort(), isEmpty, reason: 'what threw while pressing');
    expect(pressed, greaterThan(mine.length), reason: 'controls were pressed');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
