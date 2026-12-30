// Presses what a person could press on every page, with realistic data behind
// it: each button, menu item and card, one at a time. Whatever that opens (a
// sheet, a dialog, a form, another page) is closed again before the next one,
// and anything that throws is reported with the page and the control.
import 'dart:convert';
import 'dart:io';

import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/bootstrap.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/screens/shell/app_nav_rail.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:open_filex_plus/open_filex_plus.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:toastification/toastification.dart';

import '../helpers/app_harness.dart';
import '../helpers/cancelled_file_picker.dart';
import '../helpers/collect_garbage.dart';
import '../helpers/temp_folders.dart';
import '../helpers/fake_server.dart';
import '../helpers/route_arguments.dart';
import '../helpers/sample_backend.dart';

/// Controls never pressed: they leave the session or the app's frame.
const _leaveAlone = {'Logout', 'Log out', 'Open navigation menu', 'Back'};

/// At most this many controls per page, and per sheet, dialog or page one of
/// them opens.
const _perPage = 30;
const _perOpened = 12;

/// And this many of those a tab or a menu of buttons shows on the same page.
const _perUnfolded = 8;

/// What can be pressed, once each: a button is several widgets in one place
/// (an IconButton, the button it builds, the InkWell in that).
List<Element> _pressable() {
  final places = <Offset>{};
  return [
    for (final e in _pressableWidgets().evaluate())
      if (places.add(_middle(e))) e,
  ];
}

Offset _middle(Element e) {
  final box = e.renderObject! as RenderBox;
  final at = box.localToGlobal(box.size.center(Offset.zero));
  return Offset(at.dx.roundToDouble(), at.dy.roundToDouble());
}

Finder _pressableWidgets() => find
    .byElementPredicate((e) {
      final w = e.widget;
      final pressable =
          (w is ButtonStyleButton && w.onPressed != null) ||
          (w is IconButton && w.onPressed != null) ||
          (w is FloatingActionButton && w.onPressed != null) ||
          (w is ListTile && w.onTap != null) ||
          (w is InkWell && w.onTap != null) ||
          (w is PopupMenuButton);
      return pressable && !_inShellMenu(e);
    })
    .hitTestable();

/// Inside the menu beside the page on a wide window. It leaves the page, as
/// the phone's drawer (never opened here) would; the shell tests cover it.
bool _inShellMenu(Element e) {
  var inMenu = false;
  e.visitAncestorElements((a) {
    final w = a.widget;
    inMenu = w is AppNavRail || (w is AppDrawer && w.embedded);
    return !inMenu;
  });
  return inMenu;
}

String _describe(WidgetTester tester, Element e) {
  final w = e.widget;
  String? text;
  final texts = find.descendant(
    of: find.byElementPredicate((x) => x == e),
    matching: find.byType(Text),
  );
  if (texts.evaluate().isNotEmpty) {
    text = (texts.evaluate().first.widget as Text).data;
  }
  final tip = w is IconButton
      ? w.tooltip
      : (w is FloatingActionButton ? w.tooltip : null);
  return '${w.runtimeType}(${tip ?? text ?? ''})';
}

/// Buttons that send a form or say yes.
final _affirmative = RegExp(
  r'^(Save|Submit|Create|Update|Add|Apply|Confirm|Yes|OK|Ok|Delete|Approve|Reject|Next|Done|Continue|Send|Select)',
);

/// Gives every record of an answer [status], and every `can_*` and `is_*` flag
/// [flag], as the same records look later in their lives.
Object? Function(Object?) recordState(String status, {required bool flag}) {
  Object? walk(Object? v, [String key = '']) => switch (v) {
    final Map m => {
      for (final e in m.entries) '${e.key}': walk(e.value, '${e.key}'),
    },
    final List l => [for (final x in l) walk(x, key)],
    bool()
        when key.startsWith('can_') ||
            key.startsWith('is_') ||
            key.startsWith('has_') =>
      flag,
    String() when key == 'status' || key.endsWith('_status') => status,
    _ => v,
  };
  return walk;
}

/// Crawls the named pages whose index falls in [shard] of [shards], of those
/// whose route contains one of [only] (every page when it is empty).
///
/// A phone by default; [tablet] lays pages out as a tablet does, where many
/// show their wide layout.
///
/// With [forms], the screen is tall enough to show whole pages, and whatever
/// opens is filled in and sent. [answers] changes what the server says.
void crawlPages({
  required int shard,
  required int shards,
  bool tablet = false,
  bool forms = false,
  String? state,
  Object? Function(Object? answer)? answers,
  List<String> only = const [],
}) {
  final names = [
    for (final n in AppRoutes.routes.keys)
      if (!notOpenedByName.contains(n) &&
          (only.isEmpty || only.any(n.contains)))
        n,
  ]..sort();
  final mine = [
    for (var i = 0; i < names.length; i++)
      if (i % shards == shard) names[i],
  ];

  final device =
      '${tablet ? 'tablet' : 'phone'}${forms ? ', sending forms' : ''}${state == null ? '' : ', $state'}';
  testWidgets(
    'pressing everything on ${mine.length} pages throws nothing on a $device (part ${shard + 1}/$shards)',
    (tester) async {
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
      // Image caches and previews ask path_provider for a folder; give them a
      // throwaway one instead of the missing plugin.
      final folders = Directory.systemTemp.createTempSync('crawl');
      PathProviderPlatform.instance = TempFolders(folders.path);
      addTearDown(() {
        try {
          folders.deleteSync(recursive: true);
        } on FileSystemException {
          // Windows: something still holds a file in it. It is only a
          // throwaway folder under the system's temporary one.
        }
      });
      tester.view.physicalSize = tablet
          ? const Size(2048, 2732)
          : const Size(1170, 2532);
      tester.view.devicePixelRatio = tablet ? 2 : 3;
      if (forms) {
        tester.view.physicalSize = const Size(412, 2600);
        tester.view.devicePixelRatio = 1;
      }
      addTearDown(tester.view.reset);

      // The test font is far wider than the app's; layout has its own tests.
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed')) return;
        onError?.call(details);
      };
      addTearDown(() => FlutterError.onError = onError);

      final server = FakeServer();
      serveSampleData(server, change: answers);
      server.on('POST', ApiEndpoints.checkBulkPermissions, (r) {
        final checks = ((r.body as Map)['checks'] as List).cast<Map>();
        return FakeResponse(200, {
          'results': [
            for (final c in checks)
              {
                'feature': c['feature_name'],
                'action': c['action_name'],
                'has_permission': true,
              },
          ],
        });
      });

      server.on('POST', ApiEndpoints.checkSpecificPermission, (r) {
        final body = r.body as Map;
        return FakeResponse(200, {
          'feature': body['feature_name'],
          'action': body['action_name'],
          'has_permission': true,
        });
      });

      final notifications = QuietNotificationService();
      await tester.pumpWidget(
        buildApp(
          themeProvider: ThemeProvider(),
          notificationService: notifications,
          pushService: PushService(
            transport: OffPushTransport(),
            notifications: notifications,
          ),
          dio: server.dio(),
          // Never the real viewer: each press would leave one running.
          openFile: (path, {type}) async => OpenResult(),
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
          if (e != null) {
            failures.add('$where: ${e.toString().split('\n').first}');
          }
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
        var page = top();
        var cleared = false;

        /// Back on the page, with nothing open over it.
        Future<bool> reset() async {
          // Clearing the filters also clears the company on many pages, which
          // leaves them empty: open the page anew, as if never cleared.
          if (cleared) {
            cleared = false;
            nav().popUntil((r) => r.isFirst);
            await frames(name);
            nav().pushNamed(name, arguments: argumentsFor(name));
            await frames(name);
            page = top();
          }
          final here = page;
          if (here == null || !here.isActive) return false;
          nav().popUntil((r) => r == here);
          while (here.isCurrent && here.willHandlePopInternally) {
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

        /// Types something fitting into every empty field.
        Future<void> fill(String where) async {
          final fields = find
              .byType(EditableText)
              .hitTestable()
              .evaluate()
              .toList();
          for (final field in fields) {
            if (!field.mounted) continue;
            final w = field.widget as EditableText;
            if (w.readOnly || w.controller.text.isNotEmpty) continue;
            final kind = w.keyboardType.index;
            final text =
                kind == TextInputType.number.index ||
                    kind == TextInputType.phone.index
                ? '12'
                : kind == TextInputType.emailAddress.index
                ? 'rahim@example.com'
                : 'Sample';
            try {
              await tester.enterText(
                find.byElementPredicate((e) => e == field),
                text,
              );
            } on Object catch (e) {
              failures.add(
                '$where: could not type: ${e.toString().split('\n').first}',
              );
            }
          }
          await frames('$where › filled in');
        }

        /// Says yes to what is open, and to what that opens, [depth] times.
        Future<void> send(String where, {int depth = 2}) async {
          if (depth == 0) return;
          final before = top();
          if (before == page) return;
          await choose(where);
          await fill(where);
          final yes = _pressable().where((e) {
            if (e.widget is! ButtonStyleButton) return false;
            final label = find.descendant(
              of: find.byElementPredicate((x) => x == e),
              matching: find.byType(Text),
            );
            return label.evaluate().isNotEmpty &&
                _affirmative.hasMatch(
                  (label.evaluate().first.widget as Text).data ?? '',
                );
          }).toList();
          if (yes.isEmpty) return;
          final label = _describe(tester, yes.last);
          await tester.tap(
            find.byElementPredicate((e) => e == yes.last),
            warnIfMissed: false,
          );
          pressed++;
          await frames('$where › $label');
          await send('$where › $label', depth: depth - 1);
        }

        /// Presses [target]; '' when it is one to leave alone or cannot be pressed.
        Future<String> pressElement(Element target, String where) async {
          final label = _describe(tester, target);
          if (_leaveAlone.any(label.contains)) return '';
          try {
            await tester.tap(
              find.byElementPredicate((e) => e == target),
              warnIfMissed: false,
            );
          } on Object catch (e) {
            failures.add(
              '$where › $label: could not press: ${e.toString().split('\n').first}',
            );
            return '';
          }
          pressed++;
          if (RegExp(r'\((Clear|Reset)').hasMatch(label)) cleared = true;
          await frames('$where › $label');
          return label;
        }

        /// Presses the [index]th control there is now; null when there is none.
        Future<String?> press(int index, String where) async {
          final candidates = _pressable();
          return index < candidates.length
              ? pressElement(candidates[index], where)
              : null;
        }

        Set<Offset> places() => {for (final e in _pressable()) _middle(e)};

        /// Presses the control at [place]; null when there is none.
        Future<String?> pressAt(Offset place, String where) async {
          for (final e in _pressable()) {
            if (_middle(e) == place) return pressElement(e, where);
          }
          return null;
        }

        /// Presses what is in the sheet, dialog or page that [open] opens, opening
        /// it afresh each time.
        Future<void> explore(String where, Future<bool> Function() open) async {
          for (var j = -1; ; j++) {
            if (!await reset() || !await open()) return;
            final opened = top();
            if (opened == page) return;
            await choose(where);
            if (j < 0) {
              if (forms) await send(where);
              continue;
            }
            // A page reached from this one (a record's details) gets a page's
            // share; a sheet or dialog less.
            if (j >= (opened is PageRoute ? _perPage : _perOpened)) return;
            final before = places();
            final label = await press(j, where);
            if (label == null) return;
            if (label.isEmpty) continue;
            // What that opened (a picker, a confirmation) gets an answer too.
            if (top() != opened) {
              if (forms) await send('$where › $label');
              continue;
            }
            // It unfolded something (a tab, a menu of buttons): press that too.
            if (opened is! PageRoute) continue;
            for (final place
                in places().difference(before).take(_perUnfolded)) {
              if (!await reset() || !await open()) return;
              if (!places().contains(place)) await press(j, where);
              if (await pressAt(place, '$where › $label') == null) continue;
              if (forms && top() != opened) await send('$where › $label › …');
            }
          }
        }

        await choose(name);
        final unfolded = <Offset>{};
        for (var i = 0; i < _perPage; i++) {
          if (!await reset()) break;
          final before = places();
          final label = await press(i, name);
          if (label == null) break;
          if (label.isEmpty) continue;
          if (top() != page) {
            await explore(
              '$name › $label',
              () async => await press(i, name) != null,
            );
            continue;
          }
          // It unfolded something on the page: press that too.
          for (final place
              in places()
                  .difference(before)
                  .difference(unfolded)
                  .take(_perUnfolded)) {
            unfolded.add(place);
            Future<bool> unfold() async {
              if (!places().contains(place)) await press(i, name);
              return await pressAt(place, '$name › $label') != null;
            }

            if (!await reset() || !await unfold()) continue;
            if (top() != page) await explore('$name › $label › …', unfold);
          }
        }

        nav().popUntil((r) => r.isFirst);
        toastification.dismissAll();
        await frames('$name (closing)');
        server.requests.clear(); // never read here, and grows with every press
        // Without this the process keeps every page's garbage (up to 4 GB).
        await collectGarbage(tester);
      }

      toastification.dismissAll();
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 2));

      expect(
        failures.toList()..sort(),
        isEmpty,
        reason: 'what threw while pressing',
      );
      expect(
        pressed,
        greaterThan(mine.length),
        reason: 'controls were pressed',
      );
    },
    timeout: const Timeout(Duration(minutes: 30)),
  );
}
