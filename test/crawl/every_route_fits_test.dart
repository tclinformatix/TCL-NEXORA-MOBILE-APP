// Opens every page at each form factor the app ships on and records which
// pages overflow their window. Pages already known to overflow are listed in
// overflow_baseline.json; a page that starts overflowing fails the test.
//
// Regenerate the baseline after fixing layouts:
//   UPDATE_OVERFLOW_BASELINE=1 flutter test test/crawl/every_route_fits_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_server.dart';
import '../helpers/form_factors.dart';
import '../helpers/route_arguments.dart';
import '../helpers/sample_backend.dart';
import '../helpers/signed_in_app.dart';

const _baselinePath = 'test/crawl/overflow_baseline.json';
final _update = Platform.environment['UPDATE_OVERFLOW_BASELINE'] == '1';

Map<String, dynamic> _readBaseline() {
  final file = File(_baselinePath);
  if (!file.existsSync()) return {};
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

void main() {
  final baseline = _readBaseline();
  final found = <String, List<String>>{};

  tearDownAll(() {
    if (!_update) return;
    final merged = {...baseline, ...found};
    File(_baselinePath).writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert({for (final k in merged.keys.toList()..sort()) k: merged[k]})}\n',
    );
  });

  for (final factor in FormFactor.values) {
    testWidgets('every page fits a ${factor.name} window', (tester) async {
      signIn();
      factor.apply(tester);

      final server = FakeServer();
      serveSampleData(server);
      grantEverything(server);
      await pumpSignedInApp(tester, server);

      var current = '';
      final overflowing = <String>{};
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed')) {
          overflowing.add(current);
          return;
        }
        onError?.call(details);
      };
      addTearDown(() => FlutterError.onError = onError);

      final failures = <String, Set<String>>{};
      void collect(String route) {
        final e = tester.takeException();
        if (e != null) {
          (failures[route] ??= {}).add(e.toString().split('\n').first);
        }
      }

      final names =
          AppRoutes.routes.keys
              .where((n) => !notOpenedByName.contains(n))
              .toList()
            ..sort();
      for (final name in names) {
        current = name;
        final navigator = AppRoutes.navigatorKey.currentState!;
        navigator.pushNamed(name, arguments: argumentsFor(name));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          collect(name);
        }
        current = '';
        navigator.popUntil((r) => r.isFirst);
        await tester.pump(const Duration(seconds: 1));
        collect(name);
      }

      toastification.dismissAll();
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 2));

      overflowing.remove('');
      found[factor.name] = overflowing.toList()..sort();

      expect(
        failures.entries
            .map((e) => '${e.key}: ${e.value.join(' | ')}')
            .toList(),
        isEmpty,
        reason: 'pages that threw while open at ${factor.name}',
      );
      if (_update) return;

      final known = ((baseline[factor.name] as List?) ?? []).cast<String>();
      final regressed = overflowing.difference(known.toSet()).toList()..sort();
      final fixed = known.toSet().difference(overflowing).toList()..sort();
      if (fixed.isNotEmpty) {
        // ignore: avoid_print
        print(
          '${factor.name}: ${fixed.length} pages no longer overflow; '
          'regenerate the baseline to lock that in: ${fixed.join(', ')}',
        );
      }
      expect(
        regressed,
        isEmpty,
        reason: 'pages that newly overflow a ${factor.name} window',
      );
    }, timeout: const Timeout(Duration(minutes: 15)));
  }
}
